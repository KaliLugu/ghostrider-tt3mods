-- Textures PTX (RIFF « PATX »). Seul le format DXT1 est géré.
local M = {}

-- Bloc DXT1 4×4 d'une couleur unie. `rgb` : "RRGGBB", arrondi en RGB 5-6-5.
function M.bloc(rgb)
  local r, g, b = tonumber(rgb:sub(1, 2), 16), tonumber(rgb:sub(3, 4), 16), tonumber(rgb:sub(5, 6), 16)
  local c = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
  return string.pack("<I2I2I4", c, c, 0)        -- deux couleurs identiques, indices à 0
end

-- Remplit chaque bloc 4×4 de tous les niveaux de mipmap avec le bloc que renvoie
-- `zone(u, v)`, (u, v) étant le centre du bloc dans [0, 1] (u vers la droite, v vers le bas).
-- Renvoie la nouvelle texture et le nombre de blocs écrits.
function M.remplir_zones(d, zone)
  assert(d:sub(1, 4) == "RIFF" and d:sub(21, 24) == "PATX", "pas une texture RIFF PATX")
  assert(d:sub(0x3d, 0x40) == "DXT1", "seul le format DXT1 est géré")
  local largeur, hauteur = string.unpack("<I4I4", d, 0x41)

  local morceaux, n, copie = {}, 0, 1           -- copie : début de la partie pas encore recopiée
  local niveau, k = -1, 0                       -- niveau de mipmap courant, blocs déjà écrits dedans
  local function parcourir(p, fin)              -- p : position 0-based d'un en-tête de chunk
    while p + 8 <= fin do
      local id, taille = string.unpack("<c4I4", d, p + 1)
      if not id:match("^[%w_ ]+$") or #id ~= 4 then return end
      local s = p + 8
      if id == "LIST" then
        if d:sub(s + 1, s + 4) == "Levl" then niveau, k = niveau + 1, 0 end
        parcourir(s + 4, s + taille)
      elseif id == "Pixl" then
        local w, h = math.max(largeur >> niveau, 1), math.max(hauteur >> niveau, 1)
        local bw = (w + 3) // 4
        local blocs = {}
        for i = 1, taille // 8 do
          local bx, by = k % bw, k // bw
          blocs[i] = zone((bx * 4 + 2) / w, (by * 4 + 2) / h)
          k = k + 1
        end
        morceaux[#morceaux + 1] = d:sub(copie, s)
        morceaux[#morceaux + 1] = table.concat(blocs)
        copie = s + taille + 1
        n = n + taille // 8
      end
      p = s + taille
    end
  end
  parcourir(12, #d)
  assert(n > 0, "aucun bloc de pixels trouvé")
  morceaux[#morceaux + 1] = d:sub(copie)
  return table.concat(morceaux), n
end

return M
