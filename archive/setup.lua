-- GhostRider : livrée noire, phare, pilotes noirs et puissance des GSX-R (installation). Le trafic et sa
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

-- Puissance : les cinq GSX-R partagent GSXR1000R.DYN. Seul « Engine Peak torque » est multiplié :
-- la forme de la courbe, le régime max, la boîte et les aides (antipatinage, anti-wheeling du
-- .PPF) restent ceux du jeu, la puissance arrive donc au même régime, juste plus fort.
local DYN = "COMMON/TUNING/BIKES/1000/GSXR1000R.DYN"
local CH = 735.49875 -- W par cheval-vapeur

local function prop(texte, nom)
  local v = texte:match('<prop name="' .. nom:gsub("%p", "%%%0") .. '" value="([^"]*)"')
  if not v then error(DYN .. " : propriété introuvable : " .. nom) end
  return v
end

local function puissance(ttm, o)
  ttm.fichiers.modifier(DYN, function(texte)
    local omega = tonumber(prop(texte, "Engine Max Omega (rad/s)"))
    local couple = tonumber(prop(texte, "Engine Peak torque"))
    local n = tonumber(prop(texte, "Engine torque curve length"))
    local pic = 0
    for i = 1, n do
      local x, y = prop(texte, "Engine torque curve P" .. i):match("^([%d.]+);([%d.]+)$")
      pic = math.max(pic, tonumber(x) * tonumber(y))
    end
    local avant = pic * omega * couple / CH
    local apres = avant + o.puissance_bonus
    local nouveau = couple * apres / avant
    local resultat, remplaces = texte:gsub('(<prop name="Engine Peak torque" value=")[^"]*"',
      function(debut) return debut .. string.format("%.1f", nouveau) .. '"' end)
    if remplaces ~= 1 then error(DYN .. " : Engine Peak torque trouvé " .. remplaces .. " fois") end
    ttm.journal("puissance : %.0f -> %.0f ch, couple %.1f -> %.1f Nm", avant, apres, couple, nouveau)
    return resultat
  end)
end

-- Jour : le PLM principal de fichiers/ est réglé pour la nuit ; donnees/ en contient une copie
-- identique (tracé, lumières, trafic) avec les réglages d'heure d'origine du jeu.
local PLM = "WIN32/LEVELS/IOM_SNAEFELL/IOM_SNAEFELL.PLM"
local function jour(ttm)
  local plm = ttm.donnees("IOM_SNAEFELL_JOUR.PLM")
  ttm.fichiers.modifier(PLM, function() return plm end)
  ttm.journal("jour : %s remplace (%d octets)", PLM, #plm)
end

return {
  installer = function(ttm)
    local o = ttm.options
    if not o.nuit then jour(ttm) end
    if o.livree then livree(ttm, o) end
    if o.phare then phare(ttm, o) end
    if o.pilote_noir then pilotes_noirs(ttm, o) end
    if o.puissance_bonus > 0 then puissance(ttm, o) end
  end,
}
