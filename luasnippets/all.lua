local ls = require "luasnip"

local s = ls.snippet
local f = ls.function_node

return {
  s({
    trig = "getBufferName",
    name = "Nom du buffer actuel",
    dscr = "Insère le nom du fichier courant",
    snippetType = "autosnippet",
  }, {
    f(function()
      return vim.fn.expand "%:t"
    end),
  }),
}
