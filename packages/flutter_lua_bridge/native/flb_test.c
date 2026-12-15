/* Native tests for flb. Built and run with sanitizers by tool/test_native.py
 * against every bundled Lua release. */
#if defined(__linux__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L /* nanosleep and threads under -std=c99 */
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "flb.h"

#if !defined(_WIN32)
#include <pthread.h>
#include <time.h>
#endif

static int checks = 0;

#define CHECK(condition)                                                    \
  do {                                                                      \
    checks++;                                                               \
    if (!(condition)) {                                                     \
      fprintf(stderr, "%s:%d: check failed: %s\n", __FILE__, __LINE__,      \
              #condition);                                                  \
      exit(1);                                                              \
    }                                                                       \
  } while (0)

#define OK(call) CHECK((call) == FLB_OK)

static flb_value nil_value(void) {
  flb_value v;
  memset(&v, 0, sizeof(v));
  return v;
}
static flb_value integer(int64_t i) {
  flb_value v = nil_value();
  v.type = FLB_INTEGER;
  v.i = i;
  return v;
}
static flb_value number(double n) {
  flb_value v = nil_value();
  v.type = FLB_NUMBER;
  v.n = n;
  return v;
}
static flb_value boolean(int b) {
  flb_value v = nil_value();
  v.type = FLB_BOOLEAN;
  v.i = b;
  return v;
}
static flb_value bytes(const char *s, size_t length) {
  flb_value v = nil_value();
  v.type = FLB_STRING;
  v.bytes = s;
  v.length = length;
  return v;
}
static flb_value string(const char *s) { return bytes(s, strlen(s)); }
static flb_value reference(int32_t type, flb_ref ref) {
  flb_value v = nil_value();
  v.type = type;
  v.i = ref;
  return v;
}
static int is_string(const flb_value *v, const char *expected);
/* The value stored under a string key of a by-value table. */
static const flb_value *field(const flb_value *table, const char *name) {
  size_t i;
  for (i = 0; i < table->length; i++) {
    if (is_string(&table->items[2 * i], name)) return &table->items[2 * i + 1];
  }
  return NULL;
}
static int is_string(const flb_value *v, const char *expected) {
  return v->type == FLB_STRING && v->length == strlen(expected) &&
         memcmp(v->bytes, expected, v->length) == 0;
}
static int message_contains(flb_state *S, const char *text) {
  return strstr(flb_error_message(S, NULL), text) != NULL;
}

/* Runs a chunk and expects exactly one result. */
static const flb_value *eval(flb_state *S, const char *code) {
  const flb_value *results = NULL;
  size_t count = 0;
  int status = flb_run(S, code, strlen(code), "=test", &results, &count);
  if (status != FLB_OK) {
    fprintf(stderr, "eval failed: %s\n%s\n", flb_error_message(S, NULL), code);
    exit(1);
  }
  if (count != 1) {
    fprintf(stderr, "eval returned %d values: %s\n", (int)count, code);
    exit(1);
  }
  checks++;
  return results;
}

/* ---- Host callbacks ------------------------------------------------------ */

enum {
  FN_BY_VALUE = 900, FN_ADD = 1,
  FN_FAIL = 2,
  FN_CALL_BACK = 3,
  FN_SWAP = 4,
  FN_OBJECT_ID = 5,
  FN_INTERRUPT = 6,
  FN_LOADER = 7,
  FN_SEARCHER = 8,
  FN_AWAIT = 9,
  FN_CAN_YIELD = 10,
  FN_INTERRUPT_AWAIT = 11
};

static int released_functions = 0;
static int released_objects = 0;
static int64_t last_released_object = 0;
static flb_ref call_back_target = 0;

static void host_call(flb_state *S, int64_t id, const flb_value *args,
                      size_t count) {
  switch (id) {
    case FN_ADD: {
      flb_value result;
      if (count != 2 || args[0].type != FLB_INTEGER || args[1].type != FLB_INTEGER) {
        flb_fail(S, 0, "add expects two integers", 24);
        return;
      }
      result = integer(args[0].i + args[1].i);
      flb_return(S, &result, 1);
      return;
    }
    case FN_FAIL:
      flb_fail(S, 4242, "host exploded", 13);
      return;
    case FN_BY_VALUE: {
      /* Receives {name = 'n', list = {10, 20}} and 7 as plain data. */
      const flb_value *list = field(&args[0], "list");
      flb_value result;
      CHECK(count == 2 && args[0].type == FLB_TABLE_VALUE && args[0].length == 2);
      CHECK(is_string(field(&args[0], "name"), "n"));
      CHECK(list && list->type == FLB_TABLE_VALUE && list->length == 2);
      CHECK(list->items[0].type == FLB_INTEGER && list->items[1].type == FLB_INTEGER);
      /* A nested call must not disturb the copied arguments. */
      CHECK(eval(S, "return 'nested'")->type == FLB_STRING);
      CHECK(is_string(field(&args[0], "name"), "n"));
      result = integer(list->items[1].i + list->items[3].i + args[1].i);
      flb_return(S, &result, 1);
      return;
    }
    case FN_CALL_BACK: {
      /* Re-enters Lua from inside a host function; the arguments of this
       * call must survive the nested calls. */
      const flb_value *nested = NULL;
      size_t nested_count = 0;
      flb_value doubled;
      flb_value argument = integer(args[0].i);
      OK(flb_call(S, call_back_target, &argument, 1, 0, &nested, &nested_count));
      CHECK(nested_count == 1 && nested[0].type == FLB_INTEGER);
      doubled = integer(nested[0].i);
      CHECK(eval(S, "return 'nested'")->type == FLB_STRING);
      CHECK(args[0].type == FLB_INTEGER && is_string(&args[1], "kept"));
      flb_return(S, &doubled, 1);
      return;
    }
    case FN_SWAP: {
      flb_value swapped[2];
      swapped[0] = args[1];
      swapped[1] = args[0];
      flb_return(S, swapped, 2);
      return;
    }
    case FN_OBJECT_ID: {
      flb_value result = integer(args[0].id);
      CHECK(args[0].type == FLB_USERDATA);
      OK(flb_release(S, args[0].i));
      flb_return(S, &result, 1);
      return;
    }
    case FN_INTERRUPT:
      flb_interrupt(S);
      return;
    case FN_LOADER: {
      flb_value result = string("module value");
      flb_return(S, &result, 1);
      return;
    }
    case FN_SEARCHER: {
      /* Finds only "dynamic"; anything else gets an explanation string. */
      if (count >= 1 && is_string(&args[0], "dynamic")) {
        flb_ref loader = 0;
        flb_value result;
        OK(flb_function_new(S, FN_LOADER, 0, &loader));
        result = reference(FLB_FUNCTION, loader);
        flb_return(S, &result, 1);
        OK(flb_release(S, loader));
      } else {
        flb_value result = string("\n\tno host module");
        flb_return(S, &result, 1);
      }
      return;
    }
    case FN_INTERRUPT_AWAIT:
      flb_interrupt(S);
      OK(flb_yield(S, args, count));
      return;
    case FN_AWAIT:
      /* Suspends the calling coroutine, yielding the arguments. */
      OK(flb_yield(S, args, count));
      return;
    case FN_CAN_YIELD: {
      /* 1 can, 0 no host resume allows it, -1 not from this place. */
      flb_value result = integer(flb_can_yield(S));
      flb_return(S, &result, 1);
      return;
    }
    default:
      flb_fail(S, 0, "unknown host function", 21);
  }
}

static void host_release(flb_state *S, int64_t id, int32_t is_object) {
  (void)S;
  if (is_object) {
    released_objects++;
    last_released_object = id;
  } else {
    released_functions++;
  }
}

static flb_state *open(uint32_t libraries, size_t memory_limit) {
  flb_options options;
  flb_state *S;
  memset(&options, 0, sizeof(options));
  options.libraries = libraries;
  options.memory_limit = memory_limit;
  options.call = host_call;
  options.release = host_release;
  S = flb_open(&options);
  CHECK(S != NULL);
  return S;
}

static void set_host_function(flb_state *S, const char *name, int64_t id) {
  flb_ref function = 0;
  flb_value value;
  OK(flb_function_new(S, id, id == FN_BY_VALUE ? FLB_FUNCTION_BY_VALUE : 0, &function));
  value = reference(FLB_FUNCTION, function);
  OK(flb_set_global(S, name, &value));
  OK(flb_release(S, function));
}

/* ---- Tests --------------------------------------------------------------- */

static void test_library(void) {
  int version = flb_lua_version();
  CHECK(flb_abi_version() == FLB_ABI_VERSION);
  CHECK(version == 503 || version == 504 || version == 505);
  CHECK(strncmp(flb_lua_release(), "Lua 5.", 6) == 0);
  CHECK(strcmp(flb_status_name(FLB_ERROR_SYNTAX), "syntax error") == 0);
  CHECK(strcmp(flb_type_name(FLB_TABLE), "table") == 0);
}

static void test_values(flb_state *S) {
  const flb_value *results = NULL;
  size_t count = 0;
  const char *code =
      "return nil, true, 42, 42.0, 1.5, 'a\\0b', math.maxinteger, {}, print";
  OK(flb_run(S, code, strlen(code), "=values", &results, &count));
  CHECK(count == 9);
  CHECK(results[0].type == FLB_NIL);
  CHECK(results[1].type == FLB_BOOLEAN && results[1].i == 1);
  CHECK(results[2].type == FLB_INTEGER && results[2].i == 42);
  CHECK(results[3].type == FLB_NUMBER && results[3].n == 42.0);
  CHECK(results[4].type == FLB_NUMBER && results[4].n == 1.5);
  CHECK(results[5].type == FLB_STRING && results[5].length == 3);
  CHECK(memcmp(results[5].bytes, "a\0b", 3) == 0);
  CHECK(results[6].type == FLB_INTEGER && results[6].i == INT64_MAX);
  CHECK(results[7].type == FLB_TABLE && results[7].i > 0);
  CHECK(results[8].type == FLB_FUNCTION && results[8].i > 0);
  {
    flb_ref table = results[7].i, function = results[8].i;
    int32_t type = 0;
    OK(flb_ref_type(S, table, &type));
    CHECK(type == FLB_TABLE);
    OK(flb_release(S, table));
    OK(flb_release(S, function));
    CHECK(flb_ref_type(S, table, &type) == FLB_ERROR_ARGUMENT);
  }
  /* A chunk with no results, and discarding results. */
  OK(flb_run(S, "x = 1", 5, NULL, &results, &count));
  CHECK(count == 0 && results == NULL);
  OK(flb_run(S, "return {}, {}", 13, NULL, NULL, NULL));
}

static void test_globals_and_calls(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  flb_value value = integer(10);
  flb_value arguments[2];
  flb_ref function;

  OK(flb_set_global(S, "x", &value));
  OK(flb_get_global(S, "x", &out));
  CHECK(out->type == FLB_INTEGER && out->i == 10);
  OK(flb_get_global(S, "missing", &out));
  CHECK(out->type == FLB_NIL);

  CHECK(eval(S, "function divmod(a, b) return a // b, a % b end return 1")->i == 1);
  OK(flb_get_global(S, "divmod", &out));
  CHECK(out->type == FLB_FUNCTION);
  function = out->i;
  arguments[0] = integer(17);
  arguments[1] = integer(5);
  OK(flb_call(S, function, arguments, 2, 0, &out, &count));
  CHECK(count == 2 && out[0].i == 3 && out[1].i == 2);
  OK(flb_release(S, function));

  /* Globals as a table, and method calls. */
  {
    flb_ref globals = 0;
    flb_value key = string("x");
    OK(flb_globals(S, &globals));
    OK(flb_get(S, globals, &key, 0, &out));
    CHECK(out->i == 10);
    OK(flb_release(S, globals));
  }
  out = eval(S, "return { n = 5, add = function(self, d) return self.n + d end }");
  {
    flb_ref object = out->i;
    flb_value delta = integer(3);
    OK(flb_call_method(S, object, "add", &delta, 1, 0, &out, &count));
    CHECK(count == 1 && out->i == 8);
    OK(flb_release(S, object));
  }
}

static void test_tables(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  flb_ref table = 0, sequence = 0, metatable = 0;
  flb_value pairs[4], items[3], key, value;
  int64_t length = 0;
  int32_t flag = 0;

  pairs[0] = string("name");
  pairs[1] = string("lua");
  pairs[2] = integer(1);
  pairs[3] = number(2.5);
  OK(flb_table_new(S, pairs, 2, &table));
  key = string("name");
  OK(flb_get(S, table, &key, 0, &out));
  CHECK(is_string(out, "lua"));
  key = string("extra");
  value = boolean(1);
  OK(flb_set(S, table, &key, &value, 1));
  OK(flb_pairs(S, table, &out, &count));
  CHECK(count == 3);
  {
    size_t i, seen = 0;
    for (i = 0; i < count; i++) {
      const flb_value *k = &out[2 * i], *v = &out[2 * i + 1];
      if (is_string(k, "name")) seen += is_string(v, "lua");
      if (is_string(k, "extra")) seen += v->type == FLB_BOOLEAN && v->i == 1;
      if (k->type == FLB_INTEGER && k->i == 1) seen += v->n == 2.5;
    }
    CHECK(seen == 3);
  }

  /* Incremental traversal visits the same three entries. */
  {
    flb_value current = nil_value();
    size_t visited = 0;
    for (;;) {
      OK(flb_next(S, table, &current, &out, &flag));
      if (!flag) break;
      visited++;
      current = out[0];
      if (current.type == FLB_STRING) {
        /* The key bytes are only valid until the next call: keep a copy. */
        static char copy[32];
        memcpy(copy, current.bytes, current.length);
        current.bytes = copy;
      }
    }
    CHECK(visited == 3);
  }

  items[0] = string("a");
  items[1] = string("b");
  items[2] = string("c");
  OK(flb_sequence_new(S, items, 3, &sequence));
  OK(flb_length(S, sequence, 1, &length));
  CHECK(length == 3);
  OK(flb_sequence(S, sequence, &out, &count));
  CHECK(count == 3 && is_string(&out[0], "a") && is_string(&out[2], "c"));

  /* Metatables and metamethods. */
  out = eval(S, "return { __index = function(_, k) return k .. '!' end,"
                " __len = function() return 99 end }");
  metatable = out->i;
  OK(flb_set_metatable(S, table, metatable));
  key = string("ghost");
  OK(flb_get(S, table, &key, 0, &out));
  CHECK(is_string(out, "ghost!"));
  OK(flb_get(S, table, &key, 1, &out));
  CHECK(out->type == FLB_NIL);
  OK(flb_length(S, table, 0, &length));
  CHECK(length == 99);
  {
    flb_ref found = 0;
    flb_value left = reference(FLB_TABLE, metatable), right;
    OK(flb_get_metatable(S, table, &found));
    CHECK(found != 0 && found != metatable);
    right = reference(FLB_TABLE, found);
    OK(flb_equals(S, &left, &right, &flag));
    CHECK(flag == 1);
    OK(flb_release(S, found));
    OK(flb_get_metatable(S, sequence, &found));
    CHECK(found == 0);
  }
  OK(flb_set_metatable(S, table, 0));
  OK(flb_length(S, table, 0, &length));
  CHECK(length == 1);

  value = reference(FLB_TABLE, sequence);
  OK(flb_tostring(S, &value, &out));
  CHECK(out->type == FLB_STRING && strncmp(out->bytes, "table: ", 7) == 0);

  /* Raw access is only defined for tables. */
  CHECK(flb_get(S, 987654, &key, 0, &out) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "invalid reference"));

  OK(flb_release(S, table));
  OK(flb_release(S, sequence));
  OK(flb_release(S, metatable));
}

static void test_errors(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0, length = 0;
  const char *code = "local x = = 1";
  CHECK(flb_run(S, code, strlen(code), "=bad", &out, &count) == FLB_ERROR_SYNTAX);
  CHECK(out == NULL && count == 0);
  CHECK(message_contains(S, "bad:1:"));

  code = "local function inner() error('boom') end\ninner()";
  CHECK(flb_run(S, code, strlen(code), "=err", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "err:1: boom"));
  CHECK(strstr(flb_error_traceback(S, &length), "stack traceback") != NULL);
  CHECK(length > 0);
  CHECK(flb_error_host_id(S) == 0);

  /* Non-string error objects are described through __tostring. */
  code = "error(setmetatable({}, { __tostring = function() return 'custom' end }))";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "custom"));

  /* The error state is cleared by the next successful call. */
  CHECK(eval(S, "return 1")->i == 1);
  CHECK(flb_error_message(S, &length)[0] == '\0' && length == 0);
}

static void test_host_functions(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  const char *code;

  set_host_function(S, "add", FN_ADD);
  set_host_function(S, "explode", FN_FAIL);
  set_host_function(S, "call_back", FN_CALL_BACK);
  set_host_function(S, "swap", FN_SWAP);

  CHECK(eval(S, "return add(20, 22)")->i == 42);

  code = "return swap('left', 2)";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(count == 2 && out[0].i == 2 && is_string(&out[1], "left"));

  /* A host failure that Lua does not handle keeps its identity. */
  code = "explode()";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_HOST);
  CHECK(flb_error_host_id(S) == 4242);
  CHECK(message_contains(S, "host exploded"));

  /* Lua sees an ordinary string error and can rethrow it unchanged. */
  CHECK(is_string(eval(S, "local ok, e = pcall(explode) return type(e)"), "string"));
  out = eval(S, "local ok, e = pcall(explode) return tostring(ok) .. ':' .. tostring(e)");
  CHECK(is_string(out, "false:host exploded"));
  code = "local ok, e = pcall(explode) error(e, 0)";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_HOST);
  CHECK(flb_error_host_id(S) == 4242);

  /* Argument validation done by the host surfaces as an ordinary error. */
  code = "return add('x', 1)";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_HOST);
  CHECK(flb_error_host_id(S) == 0);

  /* Re-entrancy: host -> Lua -> host -> Lua. */
  out = eval(S, "return function(n) return n * 2 end");
  call_back_target = out->i;
  CHECK(eval(S, "return call_back(21, 'kept')")->i == 42);
  OK(flb_release(S, call_back_target));

  /* flb_return and flb_fail are only meaningful inside a host call. */
  CHECK(flb_return(S, NULL, 0) == FLB_ERROR_ARGUMENT);
  CHECK(flb_fail(S, 1, "x", 1) == FLB_ERROR_ARGUMENT);

  /* Collected host functions are reported to the host. */
  {
    int before = released_functions;
    flb_value nil = nil_value();
    OK(flb_set_global(S, "swap", &nil));
    OK(flb_gc(S, FLB_GC_COLLECT));
    OK(flb_gc(S, FLB_GC_COLLECT));
    CHECK(released_functions == before + 1);
  }
}

static int error_is_at(flb_state *S, const char *source, int line) {
  size_t length = 0;
  int32_t found = -1;
  const char *text = flb_error_source(S, &length, &found);
  if (!source) return text == NULL && length == 0 && found == 0;
  return text && length == strlen(source) && memcmp(text, source, length) == 0 &&
         found == line;
}

static void test_error_location(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  const char *code;
  flb_value argument;

  /* A byte order mark before the source is skipped, and counts for no line. */
  code = "\xEF\xBB\xBFreturn 1 + 1";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(count == 1 && out[0].type == FLB_INTEGER && out[0].i == 2);
  code = "\xEF\xBB\xBF";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(count == 0);
  code = "\xEF\xBB\xBF\nx = = 1";
  CHECK(flb_run(S, code, strlen(code), "=bom.lua", &out, &count) == FLB_ERROR_SYNTAX);
  CHECK(error_is_at(S, "bom.lua", 2));
  /* A runtime error: the position that starts the message. */
  code = "local t = nil\nreturn t.x";
  CHECK(flb_run(S, code, strlen(code), "=config.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "config.lua", 2));
  code = "\n\nerror('ratio 3:4: bad')";
  CHECK(flb_run(S, code, strlen(code), "@dir/a b.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "dir/a b.lua", 3));
  /* A syntax error has one too, and a chunk without a name its own form. */
  code = "x = = 1";
  CHECK(flb_run(S, code, strlen(code), "=bad.lua", &out, &count) == FLB_ERROR_SYNTAX);
  CHECK(error_is_at(S, "bad.lua", 1));
  code = "\nx = = 1";
  CHECK(flb_run(S, code, strlen(code), NULL, &out, &count) == FLB_ERROR_SYNTAX);
  CHECK(error_is_at(S, "(chunk)", 2));
  /* A message that only looks like a position is not one: a URL, the
   * message of another chunk passed on, a name with a number. */
  code = "\nerror('http://host:80: refused', 0)";
  CHECK(flb_run(S, code, strlen(code), "=net.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "net.lua", 2));
  code = "error(select(2, load('\\n\\nx = = 1', '=inner.lua')), 0)";
  CHECK(flb_run(S, code, strlen(code), "=outer.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "outer.lua", 1));
  code = "\n\nerror('task:7: failed')";
  CHECK(flb_run(S, code, strlen(code), "=job.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "job.lua", 3));
  /* error(message, 2) blames the caller, in another chunk. */
  code = "function check(v) if not v then error('missing', 2) end end";
  OK(flb_run(S, code, strlen(code), "=lib.lua", &out, &count));
  code = "\n\n\ncheck(nil)";
  CHECK(flb_run(S, code, strlen(code), "=caller.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "caller.lua", 4));
  /* An error object that is not a string, and a message without a
   * position: the line of the Lua function that raised it. */
  code = "local function f()\n  error({code = 7})\nend\nf()";
  CHECK(flb_run(S, code, strlen(code), "=object.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "object.lua", 2));
  code = "\nerror('plain message', 0)";
  CHECK(flb_run(S, code, strlen(code), "=plain.lua", &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "plain.lua", 2));
  /* An error raised in a coroutine that the host resumes. */
  out = eval(S, "return coroutine.create(load('local x = 1\\nerror(\"in thread\")', '=thread.lua'))");
  argument = *out;
  CHECK(flb_resume(S, argument.i, NULL, 0, 0, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(error_is_at(S, "thread.lua", 2));
  OK(flb_release(S, argument.i));
  /* No Lua code was involved, and nothing is left after a success. */
  CHECK(flb_numbers(S, 999999, FLB_NUMBERS, &out) == FLB_ERROR_ARGUMENT);
  CHECK(error_is_at(S, NULL, 0));
  eval(S, "return 1");
  CHECK(error_is_at(S, NULL, 0));
  CHECK(flb_error_source(NULL, NULL, NULL) == NULL);
}

static char printed[256];
static int printed_count;
static void on_print(flb_state *state, const char *line, size_t length) {
  (void)state;
  printed_count++;
  if (length >= sizeof printed) length = sizeof printed - 1;
  memcpy(printed, line, length);
  printed[length] = '\0';
}

static void test_print(void) {
  flb_options options;
  flb_state *S;
  const flb_value *out = NULL;
  size_t count = 0;
  const char *code;
  memset(&options, 0, sizeof options);
  options.libraries = FLB_LIBS_SAFE;
  options.print = on_print;
  S = flb_open(&options);
  CHECK(S != NULL);
  code = "print('a', 1, 2.5, nil, true)";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(strcmp(printed, "a\t1\t2.5\tnil\ttrue") == 0);
  code = "print()";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(printed[0] == '\0' && printed_count == 2);
  code = "print(setmetatable({}, {__tostring = function() return 'custom' end}))";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(strcmp(printed, "custom") == 0);
  /* A __tostring that fails or lies is an error of the script. */
  code = "print(setmetatable({}, {__tostring = function() return {} end}))";
  CHECK(flb_run(S, code, strlen(code), NULL, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(printed_count == 3);
  code = "print(string.rep('x', 100000))";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(printed_count == 4);
  flb_close(S);
  flb_state_release(S);
  /* Without the base library there is no print to replace. */
  options.libraries = 0;
  S = flb_open(&options);
  CHECK(S != NULL);
  code = "return print == nil";
  OK(flb_run(S, code, strlen(code), NULL, &out, &count));
  CHECK(count == 1 && out[0].type == FLB_BOOLEAN && out[0].i == 1);
  flb_close(S);
  flb_state_release(S);
}

static void test_numbers(flb_state *S) {
  const flb_value *out = NULL;
  double floats[3] = {0.5, -2.0, 1e300};
  int64_t integers[3] = {1, -2, INT64_MAX};
  double read_floats[4];
  int64_t read_integers[3];
  flb_value value, pairs[2], table;
  flb_ref ref;
  int64_t *many;

  /* Host -> Lua: one block becomes a table of floats or of integers. */
  memset(&value, 0, sizeof(value));
  value.type = FLB_NUMBERS;
  value.bytes = (const char *)floats;
  value.length = 3;
  OK(flb_set_global(S, "floats", &value));
  out = eval(S, "return #floats == 3 and math.type(floats[2]) == 'float' and "
                "floats[1] + floats[2] == -1.5 and floats[3] == 1e300 and "
                "floats[4] == nil and floats[0] == nil");
  CHECK(out->type == FLB_BOOLEAN && out->i == 1);
  value.type = FLB_INTEGERS;
  value.bytes = (const char *)integers;
  OK(flb_set_global(S, "integers", &value));
  out = eval(S, "return #integers == 3 and math.type(integers[1]) == 'integer' "
                "and integers[2] == -2 and integers[3] == math.maxinteger");
  CHECK(out->type == FLB_BOOLEAN && out->i == 1);
  /* An empty block is an empty table, and a block can be nested. */
  value.length = 0;
  value.bytes = NULL;
  OK(flb_set_global(S, "integers", &value));
  out = eval(S, "return type(integers) == 'table' and next(integers) == nil");
  CHECK(out->type == FLB_BOOLEAN && out->i == 1);
  value.type = FLB_NUMBERS;
  value.bytes = (const char *)floats;
  value.length = 2;
  pairs[0] = string("x");
  pairs[1] = value;
  memset(&table, 0, sizeof(table));
  table.type = FLB_TABLE_VALUE;
  table.items = pairs;
  table.length = 1;
  OK(flb_set_global(S, "nested", &table));
  out = eval(S, "return #nested.x == 2 and nested.x[2] == -2.0");
  CHECK(out->type == FLB_BOOLEAN && out->i == 1);
  value.length = 1;
  value.bytes = NULL;
  CHECK(flb_set_global(S, "bad", &value) == FLB_ERROR_ARGUMENT);

  /* Lua -> host: the sequence part as one block. */
  out = eval(S, "return {1, 2.5, -3, 2^53}");
  ref = out->i;
  OK(flb_numbers(S, ref, FLB_NUMBERS, &out));
  CHECK(out->type == FLB_NUMBERS && out->length == 4);
  memcpy(read_floats, out->bytes, sizeof(read_floats));
  CHECK(read_floats[0] == 1.0 && read_floats[1] == 2.5 && read_floats[2] == -3.0);
  CHECK(read_floats[3] == 9007199254740992.0);
  CHECK(flb_numbers(S, ref, FLB_INTEGERS, &out) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "element 2 is not an integer"));
  CHECK(flb_numbers(S, ref, FLB_TABLE_VALUE, &out) == FLB_ERROR_ARGUMENT);
  OK(flb_release(S, ref));
  out = eval(S, "return {7, 8.0, math.mininteger}");
  ref = out->i;
  OK(flb_numbers(S, ref, FLB_INTEGERS, &out));
  CHECK(out->type == FLB_INTEGERS && out->length == 3);
  memcpy(read_integers, out->bytes, sizeof(read_integers));
  CHECK(read_integers[0] == 7 && read_integers[1] == 8 && read_integers[2] == INT64_MIN);
  OK(flb_release(S, ref));
  /* Strings are not converted, and a metamethod is not consulted. */
  out = eval(S, "return {1, '2'}");
  ref = out->i;
  CHECK(flb_numbers(S, ref, FLB_NUMBERS, &out) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "element 2 is a string"));
  CHECK(flb_numbers(S, ref, FLB_INTEGERS, &out) == FLB_ERROR_ARGUMENT);
  OK(flb_release(S, ref));
  out = eval(S, "return setmetatable({}, {__len = function() return 5 end, "
                "__index = function() error('no') end})");
  ref = out->i;
  OK(flb_numbers(S, ref, FLB_NUMBERS, &out));
  CHECK(out->type == FLB_NUMBERS && out->length == 0);
  OK(flb_release(S, ref));
  CHECK(flb_numbers(S, 999999, FLB_NUMBERS, &out) == FLB_ERROR_ARGUMENT);
  /* A block that the by-value limit of 100000 values would refuse. */
  out = eval(S, "local t = {} for i = 1, 200000 do t[i] = i end return t");
  ref = out->i;
  OK(flb_numbers(S, ref, FLB_INTEGERS, &out));
  CHECK(out->length == 200000);
  /* A result lives until the next call: copy it before passing it back. */
  many = malloc(200000 * sizeof(int64_t));
  memcpy(many, out->bytes, 200000 * sizeof(int64_t));
  value.type = FLB_INTEGERS;
  value.bytes = (const char *)many;
  value.length = 200000;
  OK(flb_set_global(S, "many", &value));
  free(many);
  OK(flb_release(S, ref));
  out = eval(S, "return #many == 200000 and many[200000] == 200000");
  CHECK(out->type == FLB_BOOLEAN && out->i == 1);
  eval(S, "floats, integers, nested, many = nil return true");
  CHECK(strcmp(flb_type_name(FLB_NUMBERS), "numbers") == 0);
}

static void test_by_value(flb_state *S) {
  const flb_value *out = NULL;
  const flb_value *inner;
  flb_value table, pairs[4], nested_pairs[2], argument;
  const char *code;

  /* Lua -> host: a table tree with no references. */
  out = eval(S, "return {name = 'copy', [1] = 1.5, inner = {flag = true, text = 'a\\0b'}}");
  argument = *out;
  OK(flb_copy(S, &argument, &out));
  OK(flb_release(S, argument.i));
  CHECK(out->type == FLB_TABLE_VALUE && out->length == 3);
  CHECK(is_string(field(out, "name"), "copy"));
  inner = field(out, "inner");
  CHECK(inner && inner->type == FLB_TABLE_VALUE && inner->length == 2);
  CHECK(field(inner, "flag")->type == FLB_BOOLEAN && field(inner, "flag")->i == 1);
  CHECK(field(inner, "text")->length == 3);
  /* Scalars pass through unchanged. */
  argument = integer(5);
  OK(flb_copy(S, &argument, &out));
  CHECK(out->type == FLB_INTEGER && out->i == 5);

  /* What cannot be copied is rejected and leaves the state usable. */
  out = eval(S, "local t = {} t.self = t return t");
  argument = *out;
  CHECK(flb_copy(S, &argument, &out) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "cyclic"));
  OK(flb_release(S, argument.i));
  out = eval(S, "return {f = print}");
  argument = *out;
  CHECK(flb_copy(S, &argument, &out) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "function"));
  OK(flb_release(S, argument.i));
  out = eval(S, "return {[1.5] = 1}");
  argument = *out;
  CHECK(flb_copy(S, &argument, &out) == FLB_ERROR_ARGUMENT);
  OK(flb_release(S, argument.i));
  /* Metamethods are not consulted. */
  out = eval(S, "return setmetatable({}, {__index = function() error('no') end, "
                "__pairs = function() error('no') end})");
  argument = *out;
  OK(flb_copy(S, &argument, &out));
  CHECK(out->type == FLB_TABLE_VALUE && out->length == 0);
  OK(flb_release(S, argument.i));

  /* Host -> Lua: a table tree becomes a fresh table. */
  nested_pairs[0] = integer(1);
  nested_pairs[1] = string("first");
  pairs[0] = string("count");
  pairs[1] = integer(3);
  pairs[2] = string("items");
  pairs[3] = nil_value();
  pairs[3].type = FLB_TABLE_VALUE;
  pairs[3].items = nested_pairs;
  pairs[3].length = 1;
  table = nil_value();
  table.type = FLB_TABLE_VALUE;
  table.items = pairs;
  table.length = 2;
  OK(flb_set_global(S, "by_value", &table));
  CHECK(is_string(eval(S, "return by_value.count .. by_value.items[1]"), "3first"));

  /* A host function declared by value gets data, not references. */
  set_host_function(S, "sum", FN_BY_VALUE);
  CHECK(eval(S, "return sum({name = 'n', list = {10, 20}}, 7)")->i == 37);
  code = "return sum({name = 'n', list = {print}}, 7)";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "function"));
  CHECK(is_string(eval(S, "return (select(2, pcall(sum, coroutine.create(print))))"),
                  "a thread cannot be copied by value"));

  /* Calls can hand their results back by value, and call a plain field. */
  out = eval(S, "return {make = function(n) return {n = n, list = {n, n}}, 'x' end, "
                "bad = function() return print end}");
  argument = *out;
  {
    flb_value n = integer(4);
    size_t count = 0;
    OK(flb_call_field(S, argument.i, "make", &n, 1, FLB_CALL_BY_VALUE, &out, &count));
    CHECK(count == 2 && out[0].type == FLB_TABLE_VALUE && is_string(&out[1], "x"));
    CHECK(field(&out[0], "n")->i == 4 && field(&out[0], "list")->length == 2);
    CHECK(flb_call_field(S, argument.i, "bad", NULL, 0, FLB_CALL_BY_VALUE, &out,
                         &count) == FLB_ERROR_RUNTIME);
    CHECK(message_contains(S, "function"));
    CHECK(flb_call_field(S, argument.i, "absent", NULL, 0, 0, &out, &count) ==
          FLB_ERROR_RUNTIME);
  }
  OK(flb_release(S, argument.i));

  /* Modules: what require() returns. */
  OK(flb_set_module(S, "host.data", &table));
  CHECK(eval(S, "return require('host.data').count")->i == 3);
  OK(flb_get_module(S, "host.data", &out));
  CHECK(out->type == FLB_TABLE);
  OK(flb_release(S, out->i));
  argument = nil_value();
  OK(flb_set_module(S, "host.data", &argument));
  OK(flb_get_module(S, "host.data", &out));
  CHECK(out->type == FLB_NIL);
}

static void test_host_objects(flb_state *S) {
  const flb_value *out = NULL;
  flb_ref class_metatable = 0, methods = 0, object = 0, getter = 0;
  flb_value key, value;
  int before = released_objects;

  OK(flb_class_new(S, "Counter", &class_metatable));
  OK(flb_function_new(S, FN_OBJECT_ID, 0, &getter));
  key = string("id");
  value = reference(FLB_FUNCTION, getter);
  OK(flb_table_new(S, NULL, 0, &methods));
  OK(flb_set(S, methods, &key, &value, 1));
  key = string("__index");
  value = reference(FLB_TABLE, methods);
  OK(flb_set(S, class_metatable, &key, &value, 1));

  OK(flb_object_new(S, class_metatable, 777, &object));
  value = reference(FLB_USERDATA, object);
  OK(flb_set_global(S, "counter", &value));

  /* Lua calls a method; the host recovers which object it was. */
  CHECK(eval(S, "return counter:id()")->i == 777);
  out = eval(S, "return counter");
  CHECK(out->type == FLB_USERDATA && out->id == 777);
  OK(flb_release(S, out->i));
  out = eval(S, "return tostring(counter)");
  CHECK(strncmp(out->bytes, "Counter: ", 9) == 0);

  /* Only metatables made by flb_class_new can back host objects. */
  {
    flb_ref rejected = 1;
    CHECK(flb_object_new(S, methods, 1, &rejected) == FLB_ERROR_ARGUMENT);
    CHECK(rejected == 0);
  }

  /* Once unreachable from both sides the object is released to the host. */
  OK(flb_release(S, object));
  value = nil_value();
  OK(flb_set_global(S, "counter", &value));
  OK(flb_gc(S, FLB_GC_COLLECT));
  OK(flb_gc(S, FLB_GC_COLLECT));
  CHECK(released_objects == before + 1 && last_released_object == 777);

  OK(flb_release(S, class_metatable));
  OK(flb_release(S, methods));
  OK(flb_release(S, getter));
}

static void test_chunks(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  flb_ref function = 0, binary = 0, environment = 0;
  flb_value pairs[2];
  const char *code = "return (...) + offset";
  char *dumped;
  size_t dumped_length;
  flb_value argument = integer(1);

  /* A chunk with its own environment does not see the globals. */
  pairs[0] = string("offset");
  pairs[1] = integer(100);
  OK(flb_table_new(S, pairs, 1, &environment));
  OK(flb_load(S, code, strlen(code), "=env", FLB_MODE_TEXT, environment, &function));
  OK(flb_call(S, function, &argument, 1, 0, &out, &count));
  CHECK(count == 1 && out->i == 101);

  /* Dump to bytecode and load it back. */
  OK(flb_dump(S, function, 1, &out));
  CHECK(out->type == FLB_STRING && out->length > 4 && out->bytes[0] == 27);
  dumped_length = out->length;
  dumped = malloc(dumped_length);
  CHECK(dumped != NULL);
  memcpy(dumped, out->bytes, dumped_length);
  CHECK(flb_load(S, dumped, dumped_length, "=bin", FLB_MODE_TEXT, 0, &binary) ==
        FLB_ERROR_SYNTAX);
  OK(flb_load(S, dumped, dumped_length, "=bin", FLB_MODE_BINARY, environment, &binary));
  OK(flb_call(S, binary, &argument, 1, 0, &out, &count));
  CHECK(out->i == 101);
  free(dumped);

  {
    flb_ref rejected = 1;
    CHECK(flb_load(S, "x", 1, NULL, 64, 0, &rejected) == FLB_ERROR_ARGUMENT);
    CHECK(rejected == 0);
  }
  OK(flb_release(S, function));
  OK(flb_release(S, binary));
  OK(flb_release(S, environment));
}

static void test_coroutines(flb_state *S) {
  const flb_value *out = NULL;
  size_t count = 0;
  flb_ref body, thread = 0;
  flb_value argument;
  int32_t status = -1;

  out = eval(S, "return function(a)\n"
                "  local b = coroutine.yield(a + 1)\n"
                "  local c = coroutine.yield(b * 2, 'second')\n"
                "  return a + b + c\n"
                "end");
  body = out->i;
  OK(flb_thread_new(S, body, &thread));
  OK(flb_thread_status(S, thread, &status));
  CHECK(status == FLB_THREAD_SUSPENDED);

  argument = integer(1);
  CHECK(flb_resume(S, thread, &argument, 1, 0, &out, &count) == FLB_YIELD);
  CHECK(count == 1 && out->i == 2);
  argument = integer(10);
  CHECK(flb_resume(S, thread, &argument, 1, 0, &out, &count) == FLB_YIELD);
  CHECK(count == 2 && out[0].i == 20 && is_string(&out[1], "second"));
  argument = integer(100);
  OK(flb_resume(S, thread, &argument, 1, 0, &out, &count));
  CHECK(count == 1 && out->i == 111);
  OK(flb_thread_status(S, thread, &status));
  CHECK(status == FLB_THREAD_DEAD);
  CHECK(flb_resume(S, thread, NULL, 0, 0, &out, &count) == FLB_ERROR_ARGUMENT);
  OK(flb_release(S, thread));

  /* An error inside a coroutine is reported with the coroutine's traceback. */
  out = eval(S, "return function() coroutine.yield() error('in coroutine') end");
  OK(flb_release(S, body));
  body = out->i;
  OK(flb_thread_new(S, body, &thread));
  CHECK(flb_resume(S, thread, NULL, 0, 0, NULL, NULL) == FLB_YIELD);
  CHECK(flb_resume(S, thread, NULL, 0, 0, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "in coroutine"));
  CHECK(strstr(flb_error_traceback(S, NULL), "stack traceback") != NULL);
  OK(flb_thread_status(S, thread, &status));
  CHECK(status == FLB_THREAD_DEAD);
  OK(flb_release(S, thread));

  /* Closing a suspended coroutine. */
  OK(flb_thread_new(S, body, &thread));
  CHECK(flb_resume(S, thread, NULL, 0, 0, NULL, NULL) == FLB_YIELD);
  OK(flb_thread_close(S, thread));
  if (flb_lua_version() >= 504) {
    OK(flb_thread_status(S, thread, &status));
    CHECK(status == FLB_THREAD_DEAD);
  }
  OK(flb_release(S, thread));
  OK(flb_release(S, body));

  CHECK(flb_thread_status(S, 987654, &status) == FLB_ERROR_ARGUMENT);
}

/* Runs `code`, a chunk returning a function, as a new coroutine. */
static flb_ref coroutine_of(flb_state *S, const char *code) {
  flb_ref thread = 0;
  const flb_value *body = eval(S, code);
  OK(flb_thread_new(S, body->i, &thread));
  OK(flb_release(S, body->i));
  return thread;
}

static void test_yielding_host_functions(flb_state *S) {
  const int32_t Y = FLB_RESUME_HOST_YIELD;
  const flb_value *out = NULL;
  size_t count = 0;
  flb_ref thread;
  flb_value arguments[2];
  const char *code;
  int32_t status = 0;

  set_host_function(S, "await", FN_AWAIT);
  set_host_function(S, "can_yield", FN_CAN_YIELD);
  set_host_function(S, "call_back", FN_CALL_BACK);

  /* The host function suspends the coroutine with its own values, and the
   * resume arguments become its results. */
  thread = coroutine_of(S, "return function(x)\n"
                           "  local a, b = await('request', x)\n"
                           "  return a .. b\n"
                           "end");
  arguments[0] = integer(7);
  CHECK(flb_resume(S, thread, arguments, 1, Y, &out, &count) == FLB_YIELD);
  CHECK(count == 2 && is_string(&out[0], "request") && out[1].i == 7);
  arguments[0] = string("got ");
  arguments[1] = string("it");
  OK(flb_resume(S, thread, arguments, 2, Y, &out, &count));
  CHECK(count == 1 && is_string(out, "got it"));
  OK(flb_release(S, thread));

  /* It can be suspended inside pcall, as the generated wrappers call it. */
  thread = coroutine_of(S, "return function()\n"
                           "  local ok, v = pcall(await, 'p')\n"
                           "  return tostring(ok) .. ':' .. v\n"
                           "end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, &out, &count) == FLB_YIELD);
  CHECK(count == 1 && is_string(out, "p"));
  arguments[0] = integer(5);
  OK(flb_resume(S, thread, arguments, 1, Y, &out, &count));
  CHECK(is_string(out, "true:5"));
  OK(flb_release(S, thread));

  /* flb_resume_failure makes the host function raise, like flb_fail: with
   * its host id when Lua does not handle it... */
  thread = coroutine_of(S, "return function() return await('q') end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, NULL, NULL) == FLB_YIELD);
  CHECK(flb_resume_failure(S, thread, 777, "remote failed", 13, Y, &out, &count) ==
        FLB_ERROR_HOST);
  CHECK(flb_error_host_id(S) == 777);
  CHECK(message_contains(S, "remote failed"));
  OK(flb_release(S, thread));

  /* ...and as an ordinary string error when it does. */
  thread = coroutine_of(S, "return function()\n"
                           "  local ok, e = pcall(await, 'q')\n"
                           "  return tostring(ok) .. ':' .. e\n"
                           "end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, NULL, NULL) == FLB_YIELD);
  OK(flb_resume_failure(S, thread, 778, "remote failed", 13, Y, &out, &count));
  CHECK(is_string(out, "false:remote failed"));
  OK(flb_release(S, thread));

  /* Outside a coroutine the host function raises instead of yielding. */
  code = "return await('x')";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "cannot suspend"));
  CHECK(eval(S, "return can_yield()")->i == 0);

  /* Nor can a coroutine be suspended across a host function that called back
   * into Lua: that would unwind the host's stack frames. */
  out = eval(S, "return function(n) return can_yield() end");
  call_back_target = out->i;
  thread = coroutine_of(S, "return function()\n"
                           "  return can_yield(), call_back(0, 'kept')\n"
                           "end");
  OK(flb_resume(S, thread, NULL, 0, Y, &out, &count));
  CHECK(count == 2 && out[0].i == 1 && out[1].i == -1);
  OK(flb_release(S, thread));
  OK(flb_release(S, call_back_target));

  /* Only a coroutine the host runs with FLB_RESUME_HOST_YIELD: one that Lua
   * resumes cannot be suspended by a host function... */
  thread = coroutine_of(S, "return function()\n"
                           "  local co = coroutine.wrap(function() return await('in lua') end)\n"
                           "  return co()\n"
                           "end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "cannot suspend"));
  OK(flb_release(S, thread));
  CHECK(eval(S, "return coroutine.wrap(function() return can_yield() end)()")->i == 0);
  thread = coroutine_of(S, "return function()\n"
                           "  return coroutine.wrap(function() return can_yield() end)()\n"
                           "end");
  OK(flb_resume(S, thread, NULL, 0, Y, &out, &count));
  CHECK(count == 1 && out[0].i == -1);
  OK(flb_release(S, thread));

  /* ...nor through a C function that cannot be suspended. */
  thread = coroutine_of(S, "return function()\n"
                           "  local seen\n"
                           "  table.sort({ 2, 1 }, function(a, b) seen = can_yield() return a < b end)\n"
                           "  return seen\n"
                           "end");
  OK(flb_resume(S, thread, NULL, 0, Y, &out, &count));
  CHECK(count == 1 && out[0].i == -1);
  OK(flb_release(S, thread));
  thread = coroutine_of(S, "return function()\n"
                           "  table.sort({ 2, 1 }, function(a, b) await() return a < b end)\n"
                           "end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "cannot suspend"));
  OK(flb_release(S, thread));

  /* ...nor one the host resumes without the flag. */
  thread = coroutine_of(S, "return function() return await('x') end");
  CHECK(flb_resume(S, thread, NULL, 0, 0, &out, &count) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "cannot suspend"));
  OK(flb_release(S, thread));

  /* Results can be copied by value, as generated clients read them. */
  thread = coroutine_of(S, "return function() local v = await() return { got = v } end");
  CHECK(flb_resume(S, thread, NULL, 0, Y | FLB_CALL_BY_VALUE, &out, &count) == FLB_YIELD);
  CHECK(count == 0);
  arguments[0] = integer(9);
  OK(flb_resume(S, thread, arguments, 1, Y | FLB_CALL_BY_VALUE, &out, &count));
  CHECK(count == 1 && out->type == FLB_TABLE_VALUE && field(out, "got")->i == 9);
  OK(flb_release(S, thread));

  /* flb_resume_failure needs a coroutine suspended in a host function. */
  thread = coroutine_of(S, "return function() coroutine.yield() end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, NULL, NULL) == FLB_YIELD);
  CHECK(flb_resume_failure(S, thread, 1, "x", 1, Y, NULL, NULL) == FLB_ERROR_ARGUMENT);
  CHECK(message_contains(S, "not suspended in a host function"));
  OK(flb_resume(S, thread, NULL, 0, Y, NULL, NULL));
  CHECK(flb_resume_failure(S, thread, 1, "x", 1, Y, NULL, NULL) == FLB_ERROR_ARGUMENT);
  OK(flb_release(S, thread));

  /* A resume that is interrupted fails even when its code ended by
   * suspending in a host function; the coroutine stays suspended there. */
  set_host_function(S, "interrupt_await", FN_INTERRUPT_AWAIT);
  thread = coroutine_of(S, "return function() return interrupt_await() end");
  CHECK(flb_resume(S, thread, NULL, 0, Y, &out, &count) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "interrupted"));
  CHECK(flb_thread_status(S, thread, &status) == FLB_OK && status == FLB_THREAD_SUSPENDED);
  OK(flb_thread_close(S, thread));
  OK(flb_release(S, thread));
  CHECK(eval(S, "return 1")->i == 1);

  /* flb_yield and flb_can_yield are only meaningful inside a host call. */
  CHECK(flb_yield(S, NULL, 0) == FLB_ERROR_ARGUMENT);
  CHECK(flb_can_yield(S) == 0);
}

static void test_tokens(flb_state *S) {
  const flb_value *out = eval(S, "probe = setmetatable({}, { __mode = 'v' })\n"
                                  "probe[1] = {} return probe[1]");
  void *token = flb_token_new(S, out->i);
  CHECK(token != NULL);
  OK(flb_gc(S, FLB_GC_COLLECT));
  CHECK(eval(S, "return probe[1] ~= nil")->i == 1);
  /* Released as if from a finalizer; applied on the next use of the state. */
  flb_token_release(token);
  OK(flb_gc(S, FLB_GC_COLLECT));
  CHECK(eval(S, "return probe[1] == nil")->i == 1);
}

static void test_sandbox(void) {
  flb_state *S = open(FLB_LIBS_SAFE, 0);
  flb_ref loader = 0, searcher = 0;
  const char *code;

  CHECK(eval(S, "return io == nil and os == nil and debug == nil")->i == 1);
  CHECK(eval(S, "return dofile == nil and loadfile == nil")->i == 1);
  CHECK(eval(S, "return package.loadlib == nil and #package.searchers")->i == 1);
  CHECK(eval(S, "return load('return 7')()")->i == 7);
  CHECK(eval(S, "local f = load(string.dump(function() end)) return f == nil")->i == 1);
  CHECK(eval(S, "local f = load(string.dump(function() end), 'x', 'b') return f == nil")->i == 1);

  code = "return require('nowhere')";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_RUNTIME);

  OK(flb_function_new(S, FN_LOADER, 0, &loader));
  OK(flb_preload(S, "host.module", loader));
  /* Parenthesised: from Lua 5.4 on `require` also returns the loader data. */
  CHECK(is_string(eval(S, "return (require('host.module'))"), "module value"));

  OK(flb_function_new(S, FN_SEARCHER, 0, &searcher));
  OK(flb_add_searcher(S, searcher));
  CHECK(is_string(eval(S, "return (require('dynamic'))"), "module value"));
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_RUNTIME);
  CHECK(message_contains(S, "no host module"));

  OK(flb_release(S, loader));
  OK(flb_release(S, searcher));
  flb_state_release(S);

  /* The full library set keeps the unrestricted functions. */
  S = open(FLB_LIBS_ALL, 0);
  CHECK(eval(S, "return io ~= nil and os ~= nil and dofile ~= nil")->i == 1);
  CHECK(eval(S, "return type(package.loadlib) == 'function' and #package.searchers > 1")->i == 1);
  flb_state_release(S);

  /* Without the require library there is nothing to preload into. */
  S = open(FLB_LIB_BASE, 0);
  OK(flb_function_new(S, FN_LOADER, 0, &loader));
  CHECK(flb_preload(S, "m", loader) == FLB_ERROR_ARGUMENT);
  flb_state_release(S);
}

static void test_memory_limit(void) {
  flb_state *S = open(FLB_LIBS_SAFE, 0);
  size_t baseline = flb_memory_used(S);
  const char *code = "local t = {} for i = 1, 1e7 do t[i] = tostring(i) end";
  CHECK(baseline > 0);
  flb_set_memory_limit(S, baseline + 256 * 1024);
  CHECK(flb_memory_limit(S) == baseline + 256 * 1024);
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_MEMORY);
  /* The state is still usable afterwards. */
  OK(flb_gc(S, FLB_GC_COLLECT));
  CHECK(eval(S, "return 1 + 1")->i == 2);
  CHECK(flb_memory_used(S) < baseline + 256 * 1024);
  flb_state_release(S);
}

static void test_time_limit(void) {
  flb_state *S = open(FLB_LIBS_SAFE, 0);
  const char *code = "while true do end";
  CHECK(flb_time_limit(S) == 0);
  flb_set_time_limit(S, 20000);
  CHECK(flb_time_limit(S) == 20000);
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "timed out"));

  /* Lua code cannot swallow it, in a coroutine either. */
  code = "while true do pcall(function() while true do end end) end";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  code = "local co = coroutine.wrap(function() while true do end end)\n"
         "while true do pcall(co) end";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "timed out"));

  /* Each call has the whole limit, and the state stays usable. */
  CHECK(eval(S, "local n = 0 for i = 1, 100000 do n = n + i end return n")->i ==
        5000050000LL);

  /* An interruption is still reported as one. */
  set_host_function(S, "interrupt", FN_INTERRUPT);
  code = "interrupt() while true do end";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "interrupted"));

  /* Without a limit the same loop ends on its own. */
  flb_set_time_limit(S, 0);
  CHECK(eval(S, "local n = 0 for i = 1, 3000000 do n = n + 1 end return n")->i ==
        3000000);
  flb_set_time_limit(S, -5);
  CHECK(flb_time_limit(S) == 0);
  flb_state_release(S);
}

#if !defined(_WIN32)
static void sleep_ms(long ms) {
  struct timespec wait;
  wait.tv_sec = ms / 1000;
  wait.tv_nsec = (ms % 1000) * 1000000L;
  nanosleep(&wait, NULL);
}

static void *interrupt_later(void *state) {
  sleep_ms(20);
  flb_interrupt(state);
  return NULL;
}

/* Runs `code`, which never ends, and interrupts it from another thread. */
static void interrupted_from_outside(flb_state *S, const char *code) {
  pthread_t thread;
  CHECK(pthread_create(&thread, NULL, interrupt_later, S) == 0);
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "interrupted"));
  pthread_join(thread, NULL);
}
#endif

/* An interruption that arrives from another thread while the code runs: the
 * case that a hook installed on demand has to get right. */
static void test_interrupt_from_another_thread(void) {
#if !defined(_WIN32)
  int polling;
  for (polling = 0; polling < 2; polling++) {
    flb_state *S = open(FLB_LIBS_SAFE, 0);
    flb_ref thread, function;
    const flb_value *results;
    size_t count;
    pthread_t interrupter;
    const char *code;
    if (polling) OK(flb_set_interrupt_interval(S, 1000));
    interrupted_from_outside(S, "while true do end");
    interrupted_from_outside(
        S, "while true do pcall(function() while true do end end) end");
    /* In a coroutine, however it was started and however deep. */
    interrupted_from_outside(
        S, "local co = coroutine.wrap(function() while true do end end)\n"
           "while true do pcall(co) end");
    interrupted_from_outside(
        S, "local inner = coroutine.create(function() while true do end end)\n"
           "local outer = coroutine.create(function() coroutine.resume(inner) end)\n"
           "return coroutine.resume(outer)");
    /* A coroutine that was suspended when the interruption arrived, and is
     * resumed by code that caught it. */
    interrupted_from_outside(
        S, "local idle = coroutine.wrap(function()\n"
           "  coroutine.yield() while true do end end)\n"
           "idle()\n"
           "pcall(function() while true do end end)\n"
           "idle()");
    /* A coroutine the host resumes. */
    code = "return function() while true do end end";
    OK(flb_run(S, code, strlen(code), NULL, &results, &count));
    function = results[0].i;
    OK(flb_thread_new(S, function, &thread));
    CHECK(pthread_create(&interrupter, NULL, interrupt_later, S) == 0);
    CHECK(flb_resume(S, thread, NULL, 0, 0, &results, &count) ==
          FLB_ERROR_INTERRUPTED);
    pthread_join(interrupter, NULL);
    /* Nothing is left behind: the state runs at full length again. */
    CHECK(eval(S, "local n = 0 for i = 1, 3000000 do n = n + 1 end return n")->i ==
          3000000);
    CHECK(eval(S, "local co = coroutine.wrap(function()\n"
                  "  local n = 0 for i = 1, 100000 do n = n + 1 end return n end)\n"
                  "return co()")->i == 100000);
    flb_state_release(S);
  }
#endif
}

/* Many states with limits share one watcher. */
static void test_time_limit_of_several_states(void) {
  flb_state *states[4];
  const char *code = "while true do end";
  int i;
  for (i = 0; i < 4; i++) {
    states[i] = open(FLB_LIBS_SAFE, 0);
    flb_set_time_limit(states[i], 5000 * (4 - i));
  }
  for (i = 0; i < 4; i++) {
    CHECK(flb_run(states[i], code, strlen(code), NULL, NULL, NULL) ==
          FLB_ERROR_INTERRUPTED);
    CHECK(message_contains(states[i], "timed out"));
  }
  flb_state_release(states[1]);
  CHECK(flb_run(states[3], code, strlen(code), NULL, NULL, NULL) ==
        FLB_ERROR_INTERRUPTED);
  /* A limit taken away is gone, one set again counts. */
  flb_set_time_limit(states[0], 0);
  CHECK(eval(states[0], "local n = 0 for i = 1, 3000000 do n = n + 1 end return n")->i ==
        3000000);
  flb_set_time_limit(states[0], 5000);
  CHECK(flb_run(states[0], code, strlen(code), NULL, NULL, NULL) ==
        FLB_ERROR_INTERRUPTED);
  /* With a polling hook as well. */
  OK(flb_set_interrupt_interval(states[2], 1000));
  CHECK(flb_run(states[2], code, strlen(code), NULL, NULL, NULL) ==
        FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(states[2], "timed out"));
  flb_state_release(states[0]);
  flb_state_release(states[2]);
  flb_state_release(states[3]);
}

static void test_interrupt(void) {
  flb_state *S = open(FLB_LIBS_SAFE, 0);
  const char *code = "interrupt() while true do end";
  set_host_function(S, "interrupt", FN_INTERRUPT);
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  CHECK(message_contains(S, "interrupted"));

  /* Lua code cannot swallow the interruption with pcall. */
  code = "interrupt()\n"
         "while true do pcall(function() while true do end end) end";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);

  /* Nor inside a coroutine. */
  code = "interrupt()\n"
         "local co = coroutine.wrap(function() while true do end end)\n"
         "while true do pcall(co) end";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);

  /* Nor by returning right after catching it: a tail-called pcall runs no
   * further instruction of the caller, so no hook fires. */
  code = "interrupt() return pcall(function() while true do end end)";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);
  code = "interrupt()\n"
         "local ok = coroutine.resume(coroutine.create(function() while true do end end))\n"
         "return ok";
  CHECK(flb_run(S, code, strlen(code), NULL, NULL, NULL) == FLB_ERROR_INTERRUPTED);

  /* The interruption is consumed: the state runs normally again. */
  CHECK(eval(S, "local n = 0 for i = 1, 100000 do n = n + i end return n")->i ==
        5000050000LL);

  /* An interruption while no Lua code runs stops nothing, short or long. */
  flb_interrupt(S);
  CHECK(eval(S, "return 1")->i == 1);
  flb_interrupt(S);
  CHECK(eval(S, "local n = 0 for i = 1, 100000 do n = n + i end return n")->i ==
        5000050000LL);
  flb_state_release(S);
}

static void test_lifecycle(void) {
  flb_state *S = open(FLB_LIBS_SAFE, 0);
  const flb_value *out = eval(S, "return {}");
  void *token = flb_token_new(S, out->i);
  int before = released_functions;
  int32_t type = 0;

  set_host_function(S, "add", FN_ADD);
  CHECK(!flb_is_closed(S));
  flb_close(S);
  CHECK(flb_is_closed(S));
  CHECK(released_functions == before + 1);
  flb_close(S);

  CHECK(flb_run(S, "return 1", 8, NULL, NULL, NULL) == FLB_ERROR_CLOSED);
  CHECK(flb_ref_type(S, 1, &type) == FLB_ERROR_CLOSED);
  CHECK(flb_gc(S, FLB_GC_COLLECT) == FLB_ERROR_CLOSED);

  /* A token may outlive both the VM and the owner's hold on the state. */
  flb_state_release(S);
  flb_token_release(token);

  /* Releasing without closing first does not call back into the host. */
  S = open(FLB_LIBS_SAFE, 0);
  set_host_function(S, "add", FN_ADD);
  before = released_functions;
  flb_state_release(S);
  CHECK(released_functions == before);

  /* Default options. */
  S = flb_open(NULL);
  CHECK(S != NULL);
  CHECK(eval(S, "return math.type(1)")->type == FLB_STRING);
  flb_state_release(S);
}

int main(void) {
  flb_state *S;
  test_library();
  S = open(FLB_LIBS_SAFE, 0);
  test_values(S);
  test_globals_and_calls(S);
  test_tables(S);
  test_errors(S);
  test_host_functions(S);
  test_by_value(S);
  test_numbers(S);
  test_error_location(S);
  test_print();
  test_host_objects(S);
  test_chunks(S);
  test_coroutines(S);
  test_yielding_host_functions(S);
  test_tokens(S);
  flb_state_release(S);
  test_sandbox();
  test_memory_limit();
  test_interrupt();
  test_time_limit();
  test_time_limit_of_several_states();
  test_interrupt_from_another_thread();
  test_lifecycle();
  printf("flb tests passed on %s (%d checks)\n", flb_lua_release(), checks);
  return 0;
}
