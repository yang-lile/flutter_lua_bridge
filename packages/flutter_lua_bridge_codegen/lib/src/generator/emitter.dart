import 'dart:convert';

import 'model.dart';

String _dartString(String value) => jsonEncode(value).replaceAll(r'$', r'\$');
String _luaString(String value) => jsonEncode(value);
String _codec(BridgeType type) {
  if (type.nullable) {
    return 'bridgeNullable(${_codec(type.nonNullable)})';
  }
  return switch (type.name) {
    'int' => 'bridgeInt',
    'double' => 'bridgeDouble',
    'bool' => 'bridgeBool',
    'String' => 'bridgeString',
    'Uint8List' => 'bridgeBytes',
    'List' => 'bridgeList(${_codec(type.arguments.single)})',
    'Map' => 'bridgeMap(${_codec(type.arguments.last)})',
    _ => '_\$${type.name}Codec',
  };
}

String _teal(BridgeType type) {
  // Teal currently permits nil for every type. Dart nullability is still checked
  // by the generated runtime codecs, including required DTO fields.
  return switch (type.name) {
    'int' => 'integer',
    'double' => 'number',
    'bool' => 'boolean',
    'String' || 'Uint8List' => 'string',
    'void' => '()',
    'List' => '{${_teal(type.arguments.single)}}',
    'Map' => '{string: ${_teal(type.arguments.last)}}',
    _ => type.name,
  };
}

String _params(BridgeMethod method) {
  final positional = method.parameters
      .where((p) => !p.named)
      .map((p) => '${p.type.dart} ${p.name}')
      .join(', ');
  final named = method.parameters
      .where((p) => p.named)
      .map((p) => 'required ${p.type.dart} ${p.name}')
      .join(', ');
  return [
    if (positional.isNotEmpty) positional,
    if (named.isNotEmpty) '{$named}',
  ].join(', ');
}

String _resultType(BridgeMethod method) =>
    method.isAsync ? 'Future<${method.result.dart}>' : method.result.dart;

/// The Dart declarations for a contract, to be placed in a `part` of the
/// library that declares it. That library imports
/// `package:flutter_lua_bridge/flutter_lua_bridge.dart`.
String emitDart(BridgeSchema schema) {
  final module = _dartString(schema.bridgeModule);
  final out = StringBuffer()
    // The support names of the runtime are `@internal`: only generated code
    // may use them.
    ..writeln('// ignore_for_file: invalid_use_of_internal_member')
    ..writeln(
      '/// Identifies the contract of this library as a Lua script sees it. '
      'It changes when a script written for one version may not work with '
      'the other: compare it with the fingerprint a delivered script was '
      'built with before loading the script.',
    )
    ..writeln(
      'const ${schema.fingerprintConstant} = ${_dartString(schema.fingerprint)};',
    )
    ..writeln('const _\$bridgeLua = ${_dartString(emitLua(schema))};');
  for (final enumeration in schema.enums) {
    final name = enumeration.name;
    out.writeln('final _\$${name}Codec = BridgeCodec<$name>(');
    out.writeln('(value, path) => switch (value) {');
    for (final e in enumeration.values.entries) {
      out.writeln('$name.${e.key} => ${_dartString(e.value)},');
    }
    out.writeln('}, (value, path) => switch (value) {');
    for (final e in enumeration.values.entries) {
      out.writeln('${_dartString(e.value)} => $name.${e.key},');
    }
    out.writeln(
      '_ => throw LuaTypeException(path, ${_dartString(name)}, value), });',
    );
  }
  for (final data in schema.data) {
    final name = data.name;
    out.writeln(
      'final _\$${name}Codec = BridgeCodec<$name>((value, path) => BridgeTable({',
    );
    for (final f in data.fields) {
      out.writeln(
        '${_dartString(f.luaName)}: ${_codec(f.type)}.encode(value.${f.name}, "\$path.${f.luaName}"),',
      );
    }
    out.writeln(
      '}), (value, path) { final fields = bridgeFields(value, path); return $name(',
    );
    for (final f in data.fields) {
      out.writeln(
        '${f.named ? '${f.name}: ' : ''}${_codec(f.type)}.decode(fields[${_dartString(f.luaName)}], "\$path.${f.luaName}"),',
      );
    }
    out.writeln('); });');
  }
  for (final api in schema.apis) {
    final name = api.name;
    if (!api.isLua) {
      out.writeln(
        '/// Exposes [api] to Lua as the module `${api.module}`; null removes it.',
      );
      out.writeln(
        'void register$name($name? api, {required LuaRuntime runtime}) {',
      );
      out.writeln('runtime.ensureModule($module, source: _\$bridgeLua);');
      out.writeln(
        'runtime.registerDart(module: ${_dartString(api.module)}, methods: api == null ? null : {',
      );
      for (final method in api.methods) {
        final path = '$name.${method.name}';
        out.writeln(
          '${_dartString(method.luaName)}: BridgeHostMethod((arguments) {',
        );
        out.writeln(
          'bridgeArgumentCount(arguments, ${method.parameters.length}, ${_dartString(path)});',
        );
        final args = <String>[];
        for (var i = 0; i < method.parameters.length; i++) {
          final p = method.parameters[i];
          args.add(
            '${p.named ? '${p.name}: ' : ''}${_codec(p.type)}.decode(arguments[$i], ${_dartString('$path.${p.name}')})',
          );
        }
        final call = 'api.${method.name}(${args.join(', ')})';
        final encode = method.result.name == 'void'
            ? null
            : '${_codec(method.result)}.encode';
        if (method.isAsync) {
          // The runtime suspends the calling Lua code until the future
          // completes; Lua receives its encoded value.
          out.writeln(
            encode == null
                ? 'return $call.then((_) => null);'
                : 'return $call.then((value) => $encode(value, ${_dartString('$path.result')}));',
          );
        } else if (encode == null) {
          out.writeln('$call; return null;');
        } else {
          out.writeln('return $encode($call, ${_dartString('$path.result')});');
        }
        out.writeln('}, isVoid: ${method.result.name == 'void'}),');
      }
      out.writeln('}); }');
      continue;
    }
    final client = '${name}Client';
    out.writeln(
      '/// Calls the Lua module `${api.module}`, which implements [$name]. '
      'A method that fails throws a [LuaBridgeException].',
    );
    out.writeln('class $client implements $name {');
    out.writeln('/// Binds to the already loaded module `${api.module}`.');
    out.writeln(
      '$client({required LuaRuntime runtime}): _binding = runtime.bindLua(module: ${_dartString(api.module)}, methods: [${api.methods.map((m) => _dartString(m.luaName)).join(', ')}]);',
    );
    out.writeln(
      '/// Loads [source] as the module `${api.module}` and binds to it.',
    );
    out.writeln(
      'factory $client.load({required LuaRuntime runtime, required String source}) {',
    );
    out.writeln('runtime.ensureModule($module, source: _\$bridgeLua);');
    out.writeln(
      'runtime.loadModule(${_dartString(api.module)}, source: source);',
    );
    out.writeln('return $client(runtime: runtime); }');
    out.writeln('final LuaBinding _binding;');
    for (final method in api.methods) {
      final path = '$name.${method.name}';
      final args = method.parameters
          .map(
            (p) =>
                '${_codec(p.type)}.encode(${p.name}, ${_dartString('$path.${p.name}')})',
          )
          .join(', ');
      final isVoid = method.result.name == 'void';
      final call =
          '${method.isAsync ? 'await ' : ''}_binding.${method.isAsync ? 'callAsync' : 'call'}(${_dartString(method.luaName)}, [$args], isVoid: $isVoid)';
      out.writeln(
        '@override ${_resultType(method)} ${method.name}(${_params(method)})${method.isAsync ? ' async' : ''} {',
      );
      if (isVoid) {
        out.writeln('$call;');
      } else {
        out.writeln(
          'return ${_codec(method.result)}.decode($call, ${_dartString('$path.result')});',
        );
      }
      out.writeln('}');
    }
    out.writeln('}');
  }
  return out.toString();
}

/// The Lua protocol glue for a contract. It is embedded in the generated Dart
/// and loaded as the module [BridgeSchema.bridgeModule]. `bindXxx` checks
/// that an implementation has every method, `getXxx` returns the Dart
/// implementation of an interface.
String emitLua(BridgeSchema schema) {
  final out = StringBuffer(
    '-- Generated by flutter_lua_bridge. Do not edit.\n'
    '-- This file is protocol glue. Put business logic in the modules above.\n'
    'local bridge = {}\n',
  );
  for (final api in schema.apis) {
    out.writeln(
      'function bridge.${api.isLua ? 'bind' : 'get'}${api.name}(${api.isLua ? 'implementation' : ''})',
    );
    if (!api.isLua) {
      out.writeln(
        '  local implementation = require(${_luaString(api.module)})',
      );
    }
    out.writeln(
      '  assert(type(implementation) == "table", "${api.name} must be a table")',
    );
    for (final method in api.methods) {
      out.writeln(
        '  assert(type(rawget(implementation, ${_luaString(method.luaName)})) == "function", "${api.name}.${method.luaName} is missing")',
      );
    }
    out.writeln('  return implementation\nend');
  }
  out.writeln('return bridge');
  return out.toString();
}

/// Teal declarations for the module [BridgeSchema.bridgeModule].
String emitTeal(BridgeSchema schema) {
  final out = StringBuffer(
    '-- Generated by flutter_lua_bridge. Do not edit.\n'
    '-- Types for require("${schema.bridgeModule}"); use them from your '
    'editable .tl implementation.\n'
    '-- Contract fingerprint: ${schema.fingerprint}\n'
    'local record BridgeContract\n',
  );
  for (final enumeration in schema.enums) {
    out.writeln('  enum ${enumeration.name}');
    for (final value in enumeration.values.values) {
      out.writeln('    ${_luaString(value)}');
    }
    out.writeln('  end');
  }
  for (final data in schema.data) {
    out.writeln('  record ${data.name}');
    for (final field in data.fields) {
      out.writeln('    ${field.luaName}: ${_teal(field.type)}');
    }
    out.writeln('  end');
  }
  for (final api in schema.apis) {
    out.writeln('  record ${api.name}');
    for (final method in api.methods) {
      out.writeln(
        '    ${method.luaName}: function(${method.parameters.map((p) => _teal(p.type)).join(', ')}): ${_teal(method.result)}',
      );
    }
    out.writeln('  end');
    out.writeln(
      '  ${api.isLua ? 'bind' : 'get'}${api.name}: function(${api.isLua ? api.name : ''}): ${api.name}',
    );
  }
  out.writeln('end\nreturn BridgeContract');
  return out.toString();
}
