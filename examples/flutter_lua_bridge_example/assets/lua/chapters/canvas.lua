-- Chapter 8: Lua decides what to draw, Dart draws it. draw() returns a
-- display list, plain data that Dart paints with a CustomPainter. One call
-- per frame crosses the boundary, however many shapes there are.
--
-- Shapes: { op = "circle", x, y, r, color, stroke }  (stroke: an outline
--                                                    of that width)
--         { op = "line", x1, y1, x2, y2, width, color }
--         { op = "text", x, y, text, size, color }
-- Colors are 0xAARRGGBB integers.

local function hand(ops, cx, cy, angle, length, width, color)
  ops[#ops + 1] = {
    op = "line", x1 = cx, y1 = cy,
    x2 = cx + math.sin(angle) * length, y2 = cy - math.cos(angle) * length,
    width = width, color = color,
  }
end

-- t: seconds since the start; width, height: the size of the canvas;
-- language: "zh" or "en", for the text.
function draw(t, width, height, language)
  local ops = {}
  local cx, cy = width / 2, height / 2
  local radius = math.min(width, height) / 2 - 16

  -- Planets on their orbits.
  for i = 1, 6 do
    local orbit = radius * i / 7
    local angle = t * (1.2 / i) + i
    ops[#ops + 1] = {
      op = "circle", x = cx, y = cy, r = orbit, color = 0x33FFFFFF, stroke = 1,
    }
    ops[#ops + 1] = {
      op = "circle",
      x = cx + math.cos(angle) * orbit, y = cy + math.sin(angle) * orbit,
      r = 4 + i, color = 0xFF000000 | ((40 * i) << 16) | ((200 - 20 * i) << 8) | 255,
    }
  end

  -- A clock driven by t.
  local seconds = t % 60
  hand(ops, cx, cy, seconds / 60 * 2 * math.pi, radius * 0.9, 2, 0xFFFF5252)
  hand(ops, cx, cy, t / 3600 * 2 * math.pi, radius * 0.6, 4, 0xFFFFFFFF)
  ops[#ops + 1] = { op = "circle", x = cx, y = cy, r = 6, color = 0xFFFFFFFF }

  ops[#ops + 1] = {
    op = "text", x = 12, y = 12, size = 14, color = 0xFFB0BEC5,
    text = string.format(
      language == "en" and "t = %.1f s, %d shapes" or "t = %.1f s, %d 个图形", t, #ops + 1),
  }
  return ops
end
