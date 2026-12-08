-- Prefabs .PPF du moteur : XML, fins de ligne CRLF, un acteur racine dont les enfants
-- précèdent la ligne "\t<IgnoredChildren />" qui le termine.
local M = {}

local FIN_RACINE = "\t<IgnoredChildren />\r\n</actor>"

-- Ajoute `bloc` (un <actor>…</actor> complet, CRLF final compris) comme dernier enfant de
-- l'acteur racine.
function M.ajouter_enfant(ppf, bloc)
  local dernier
  local i = ppf:find(FIN_RACINE, 1, true)
  while i do
    dernier = i
    i = ppf:find(FIN_RACINE, i + 1, true)
  end
  if not dernier or not ppf:sub(dernier + #FIN_RACINE):match("^%s*$") then
    error("PPF inattendu : fin de l'acteur racine introuvable")
  end
  return ppf:sub(1, dernier - 1) .. bloc .. ppf:sub(dernier)
end

return M
