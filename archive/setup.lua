-- GhostRider : livrée noire, phare et pilotes noirs des GSX-R (installation). Le trafic et sa
-- touche sont entièrement dans natif/trafic.dll : pas de partie `demarrer`.
local ppf = require("ppf")
local ptx = require("ptx")

local MOTOS = { "SZK001", "SZK002", "SZK003", "SZK004", "SZK005" }
-- Textures des pilotes de ces cinq motos (Dunlop, Anderson, Dunn, Anderson 2023, Evans 2023).
-- RIDER006 sert aussi à Michael Dunlop en Supersport.
local PILOTES = { "RIDER006", "RIDER014", "RIDER018", "RIDER054", "RIDER057" }

local function couleur(o, nom)
  local rgb = o[nom]:match("^#?(%x%x%x%x%x%x)$")
  if not rgb then error(nom .. " : couleur attendue sous la forme RRGGBB : " .. o[nom]) end
  return rgb
end

-- Livrée unie (reprise de black_gsxr) : la texture de couleur du carénage est recalculée à
-- partir de celle du jeu au lieu d'être livrée toute faite (5 × 11 Mo).
local function livree(ttm, o)
  local rgb = couleur(o, "couleur")
  local bloc = ptx.bloc(rgb)
  for _, moto in ipairs(MOTOS) do
    local chemin = "WIN32/GRAPH/VEHICLES/" .. moto .. "/TEXTURES/FAIRBODY_D.PTX"
    local texture, blocs = ptx.remplir_zones(ttm.fichiers.origine(chemin), function() return bloc end)
    ttm.fichiers.ecrire(chemin, texture)
    ttm.journal("%s : %d blocs, #%s", moto, blocs, rgb)
  end
end

-- Ajoute l'acteur « Phare » aux cinq GSX-R au lieu de remplacer leurs .PPF : un autre mod
-- peut modifier les mêmes fichiers.
local function phare(ttm, o)
  local modele = ttm.donnees("phare.xml")
  for i, moto in ipairs(MOTOS) do
    local bloc = modele:gsub("{(%w+)}", {
      uid = tostring(700000100 + i),
      intensite = string.format("%g", o.phare_intensite),
      portee = string.format("%g", o.phare_portee),
    })
    ttm.fichiers.modifier("COMMON/ARCHETYPES/GAMEPLAY/VEHICLES/" .. moto .. "_BIKE.PPF",
      function(texte) return ppf.ajouter_enfant(texte, bloc) end)
  end
end

-- Pilotes noirs (repris du mod black_rider) : la texture de couleur est recalculée à partir de
-- celle du jeu. Toutes les textures de pilote sont rangées en quarts : moitié gauche =
-- combinaison, quart haut droit = casque et visière, quart bas droit = gants et bottes.
-- Le relief (_N) et la matière (_M) ne changent pas : le cuir reste visible.
local function pilotes_noirs(ttm, o)
  local cuir, casque = couleur(o, "pilote_cuir"), couleur(o, "pilote_casque")
  local b_cuir, b_casque = ptx.bloc(cuir), ptx.bloc(casque)
  local function zone(u, v)
    if u >= 0.5 and v < 0.5 then return b_casque end
    return b_cuir
  end
  for _, pilote in ipairs(PILOTES) do
    local chemin = "WIN32/GRAPH/CHARACTERS/RIDER/TEXTURES/" .. pilote .. "_D.PTX"
    local texture, blocs = ptx.remplir_zones(ttm.fichiers.origine(chemin), zone)
    ttm.fichiers.ecrire(chemin, texture)
    ttm.journal("%s : %d blocs, cuir #%s, casque #%s", pilote, blocs, cuir, casque)
  end
end

-- Éclat des feux arrière du trafic : EmissiveRangeMax1 des matériaux GHR05A et GHRTRK1A, posés par
-- fichiers/ (sources/feux_texture.pl), réécrit à la valeur de l'option.
local function feux_trafic(ttm, o)
  for _, nom in ipairs({ "GHR05A", "GHRTRK1A" }) do
    ttm.fichiers.modifier("WIN32/GRAPH/TRACKS/COMMON/PROPS/PMA/" .. nom .. ".PMA", function(d)
      local i = d:find("EmissiveRangeMax1\5\0\0\0", 1, true)
      if not i then error(nom .. ".PMA : EmissiveRangeMax1 introuvable") end
      local p = i + 21
      return d:sub(1, p - 1) .. string.pack("<f", o.feux_eclat) .. d:sub(p + 4)
    end)
  end
  ttm.journal("feux arriere du trafic : eclat %g", o.feux_eclat)
end

return {
  installer = function(ttm)
    local o = ttm.options
    feux_trafic(ttm, o)
    if o.livree then livree(ttm, o) end
    if o.phare then phare(ttm, o) end
    if o.pilote_noir then pilotes_noirs(ttm, o) end
  end,
}
