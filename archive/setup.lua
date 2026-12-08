-- GhostRider : phare des GSX-R (installation), touche du trafic (en jeu).
local ppf = require("ppf")

local MOTOS = { "SZK001", "SZK002", "SZK003", "SZK004", "SZK005" }

return {
  -- Ajoute l'acteur « Phare » aux cinq GSX-R au lieu de remplacer leurs .PPF : un autre mod
  -- peut modifier les mêmes fichiers.
  installer = function(ttm)
    local o = ttm.options
    if not o.phare then return end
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
  end,

  -- Le trafic roule dans natif/trafic.dll ; ici, seulement la touche qui l'arrête ou le relance.
  demarrer = function(ttm)
    local trafic = ttm.natif["trafic"]
    ttm.sur("touche", function(code, appuyee)
      if appuyee and code == ttm.options.touche_trafic then
        local actif = trafic.basculer()
        ttm.journal("trafic %s", actif ~= 0 and "en marche" or "arrêté")
      end
    end)
  end,
}
