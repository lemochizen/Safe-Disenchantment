-- Safe Disenchantment (SDE) — addon pour WoW Forever
-- Repère à l'hôtel des ventes les armes et armures en achat immédiat dont le désenchantement rapporte plus que le prix,
-- et suit le résultat réel de chaque désenchantement. Voir README.md ; licences tierces : THIRD-PARTY-NOTICES.md.

local ADDON_NAME = ...
if type(ADDON_NAME) ~= "string" then ADDON_NAME = "SDE" end

-- ---------------------------------------------------------------------------
-- Réglages
-- ---------------------------------------------------------------------------
local AH_CUT = 0.95                 -- 5 % de frais de vente à l'HDV
local DEFAULT_MIN_PROFIT = 20000    -- gain net moyen minimum (2 g, en cuivre) sous lequel une offre n'est pas affichée (/sde profit)

-- Prix de référence des composants : quelques chiffres gardés entre deux visites (jamais les lots)
local MAT_HIST_MAX = 12             -- nombre de prix gardés par composant (un par visite à l'HDV)
local MAT_HIST_MIN = 3              -- visites nécessaires avant d'utiliser la médiane
local MAT_HIST_GAP = 600            -- secondes : deux scans plus proches remplacent la même entrée
local MAT_SPIKE_TOLERANCE = 1.10    -- un prix courant au-dessus de 110 % de la médiane est ramené à ce plafond
local MAT_ANOMALY = 0.25            -- écart à la médiane signalé dans la fenêtre
local LEDGER_MAX = 40               -- achats gardés pour /sde bilan
local MAX_DISPLAY_ITEMS = 50        -- nombre d'offres affichées (liste défilante)
local VERIFY_MAX = 70               -- nombre max d'annonces vérifiées une à une par scan (≈ 0,6 s chacune)
-- Barre de progression : nombre de lots attendus par catégorie (remplacé par le dernier scan complet)
local DEFAULT_JOB_LOTS = { ["4:2"] = 23600, ["4:3"] = 450, ["4:4"] = 75, ["2:2"] = 3500, ["2:3"] = 225, ["2:4"] = 40 }
local MAX_BROWSE_PAGES = 60         -- garde-fou : pages de 500 lignes lues par catégorie (le tri par prix n'est pas respecté : on lit tout)
local MAT_BROWSE_PAGES = 20         -- idem pour la catégorie des composants (petite : quelques dizaines d objets)
local MIN_MATS_FROM_BROWSE = 12     -- sous ce nombre de composants vus, on complète composant par composant
local THROTTLE_MAX_WAIT = 15        -- secondes max d'attente du throttle (il peut rester bloqué sur Forever)
local BROWSE_TIMEOUT = 10           -- secondes avant de passer à l'étape suivante si l'HDV ne répond pas
local ITEM_TIMEOUT = 6
local COMMODITY_TIMEOUT = 5
local QUEUE_RETRY = 0.5             -- délai entre deux tentatives d'envoi pendant le throttle de l'HDV
local FRAGILE_QTY = 5               -- composant proposé en moins de N unités : prix peu fiable (une seule annonce haute peut tromper)
local FRAGILE_HAIRCUT = 0.6         -- on ne compte alors que 60 % de son prix
local INFO_WAIT_MAX = 12            -- secondes max d'attente du chargement des infos d'objets (arrêt anticipé si plus de progrès)
local PURCHASE_TIMEOUT = 3          -- secondes d'attente de la confirmation d'achat par l'HDV (sans réponse : ligne retirée)
local WINDOW_WIDTH = 760
local ROW_HEIGHT = 24
-- Marge fixe : l'achat doit coûter au plus 95 % de la valeur de revente nette. Coussin contre une table de
-- désenchantement imparfaite et la baisse des cours ; invisible dans les colonnes. Toutes les offres au-dessus du
-- gain minimum sont affichées, quel que soit leur risque (colonnes Risque et Pire cas).
local MARGIN_PCT = 5

-- Emplacements non désenchantables
local EXCLUDED_EQUIP = {
    INVTYPE_BODY   = true,
    INVTYPE_TABARD = true,
    INVTYPE_RELIC  = true,
}

-- Objets impossibles à désenchanter malgré leur qualité et leur type (baguettes d'enchanteur, récompenses JcJ,
-- objets de réputation, etc.) : 1 802 itemID. Source : addon Molinari (p3lim), data/Vanilla/nondisenchantable.lua,
-- généré à partir des données du jeu, licence MIT (Copyright (c) 2009-2026 Adrian L Lange). Relevé le 2026-12-16.
-- Confirmé en jeu sur Forever : Greater Magic Wand (11288) refuse le désenchantement.
local NO_DISENCHANT = {}
for id in ([[
4614,5387,11287,11288,11289,11290,12584,13209,15200,16315,16335,16336,16337,16341,16342,16345,16367,16369,
16370,16391,16392,16393,16394,16395,16396,16397,16398,16399,16400,16401,16402,16403,16405,16406,16409,16410,
16411,16412,16413,16414,16415,16416,16417,16418,16419,16420,16421,16422,16423,16424,16425,16426,16427,16428,
16429,16430,16431,16432,16433,16434,16435,16436,16437,16438,16439,16440,16441,16442,16443,16444,16445,16446,
16447,16448,16449,16450,16451,16452,16453,16454,16455,16456,16457,16458,16459,16460,16461,16462,16463,16464,
16465,16466,16467,16468,16469,16470,16471,16472,16473,16474,16475,16476,16477,16478,16479,16480,16481,16482,
16483,16484,16485,16486,16487,16488,16489,16490,16491,16492,16493,16494,16495,16496,16497,16498,16499,16500,
16501,16502,16503,16504,16505,16506,16507,16508,16509,16510,16513,16514,16515,16516,16517,16518,16519,16521,
16522,16523,16524,16525,16526,16527,16528,16529,16530,16531,16532,16533,16534,16535,16536,16537,16538,16539,
16540,16541,16542,16543,16544,16545,16546,16547,16548,16549,16550,16551,16552,16553,16554,16555,16556,16557,
16558,16559,16560,16561,16562,16563,16564,16565,16566,16567,16568,16569,16570,16571,16572,16573,16574,16575,
16576,16577,16578,16579,16580,17562,17563,17564,17565,17566,17567,17568,17569,17570,17571,17572,17573,17574,
17575,17576,17577,17578,17579,17580,17581,17582,17583,17584,17585,17586,17587,17588,17589,17590,17591,17592,
17593,17594,17595,17596,17597,17598,17599,17600,17601,17602,17603,17604,17605,17606,17607,17608,17609,17610,
17611,17612,17613,17614,17615,17616,17617,17618,17619,17620,17621,17622,17623,17624,17625,17690,17691,17900,
17901,17902,17903,17904,17905,17906,17907,17908,17909,18348,18427,18428,18429,18430,18432,18434,18435,18436,
18437,18438,18440,18441,18442,18443,18444,18445,18447,18448,18449,18452,18453,18454,18455,18456,18457,18461,
18713,18715,18747,18825,18826,18827,18828,18830,18831,18833,18834,18835,18836,18837,18838,18840,18843,18844,
18845,18846,18847,18848,18849,18850,18851,18852,18853,18854,18855,18856,18857,18858,18859,18860,18862,18863,
18864,18865,18866,18867,18868,18869,18871,18873,18874,18876,18877,19083,19084,19085,19086,19087,19088,19089,
19090,19091,19092,19093,19094,19095,19096,19097,19098,19099,19100,19101,19102,19103,19104,19308,19309,19310,
19311,19312,19315,19319,19320,19321,19323,19324,19325,19510,19511,19512,19513,19514,19515,19516,19517,19518,
19519,19520,19521,19522,19523,19524,19525,19526,19527,19528,19529,19530,19531,19532,19533,19534,19535,19536,
19537,19538,19539,19540,19541,19542,19543,19544,19545,19546,19547,19548,19549,19550,19551,19552,19553,19554,
19555,19556,19557,19558,19559,19560,19561,19562,19563,19564,19565,19566,19567,19568,19569,19570,19571,19572,
19573,19574,19575,19576,19577,19578,19579,19580,19581,19582,19583,19584,19585,19586,19587,19588,19589,19590,
19591,19592,19593,19594,19595,19596,19597,19598,19599,19600,19601,19602,19603,19604,19605,19606,19607,19608,
19609,19610,19611,19612,19613,19614,19615,19616,19617,19618,19619,19620,19621,19812,19822,19823,19824,19825,
19826,19827,19828,19829,19830,19831,19832,19833,19834,19835,19836,19838,19839,19840,19841,19842,19843,19845,
19846,19848,19849,20033,20034,20041,20042,20043,20044,20045,20046,20047,20048,20049,20050,20051,20052,20053,
20054,20055,20056,20057,20058,20059,20060,20061,20068,20069,20070,20071,20072,20073,20088,20089,20090,20091,
20092,20093,20094,20095,20096,20097,20098,20099,20100,20101,20102,20103,20104,20105,20106,20107,20108,20109,
20110,20111,20112,20113,20114,20115,20116,20117,20118,20119,20120,20121,20122,20123,20124,20125,20126,20127,
20128,20129,20150,20151,20152,20153,20154,20155,20156,20157,20158,20159,20160,20161,20162,20163,20164,20165,
20166,20167,20168,20169,20170,20171,20172,20173,20174,20175,20176,20177,20178,20179,20180,20181,20182,20183,
20184,20185,20186,20187,20188,20189,20190,20191,20192,20193,20194,20195,20196,20197,20198,20199,20200,20201,
20202,20203,20204,20205,20206,20207,20208,20209,20210,20211,20212,20214,20220,20406,20407,20408,20425,20426,
20427,20428,20429,20430,20431,20434,20437,20438,20439,20440,20441,20442,20443,20444,20487,20488,21115,21116,
21117,21118,21119,21120,21189,21190,21196,21197,21198,21199,21200,21201,21202,21203,21204,21205,21206,21207,
21208,21209,21210,21392,21393,21394,21395,21396,21397,21398,21399,21400,21401,21402,21403,21404,21405,21406,
21407,21408,21409,21410,21411,21412,21413,21414,21415,21416,21417,21418,21563,21565,21566,21567,21568,22651,
22672,22673,22676,22740,22741,22747,22748,22749,22750,22752,22753,22843,22852,22855,22856,22857,22858,22859,
22860,22862,22863,22864,22865,22867,22868,22869,22870,22872,22873,22874,22875,22876,22877,22878,22879,22880,
22881,22882,22883,22884,22885,22886,22887,23206,23207,23243,23244,23251,23252,23253,23254,23255,23256,23257,
23258,23259,23260,23261,23262,23263,23264,23272,23273,23274,23275,23276,23277,23278,23279,23280,23281,23282,
23283,23284,23285,23286,23287,23288,23289,23290,23291,23292,23293,23294,23295,23296,23297,23298,23299,23300,
23301,23302,23303,23304,23305,23306,23307,23308,23309,23310,23311,23312,23313,23314,23315,23316,23317,23318,
23319,23451,23452,23453,23454,23455,23456,23464,23465,23466,23467,23468,23469,23558,23570,205420,206381,206382,
206386,206387,206388,206954,208196,208414,208484,208689,208849,208851,209420,209611,209612,209613,209614,
209615,209616,209617,209618,209619,209620,209621,209622,209623,209624,209625,209626,210195,210534,210696,
211384,211472,211500,211856,211857,212580,212581,212582,212583,212584,212585,212586,212587,212588,212589,
212590,213087,213088,215371,216495,216496,216497,216498,216499,216500,216501,216502,216503,216504,216505,
216506,216507,216508,216509,216510,216511,216512,216513,216514,216515,216516,216517,216518,216519,216520,
216521,216522,216607,216615,216620,216621,216622,216623,216698,216699,216700,216701,216702,216703,216704,
216705,216706,216707,216884,216938,216939,216941,217287,219021,219022,219023,219024,219135,219136,219137,
219223,219326,219343,219345,220173,220536,220621,220649,220794,220795,220796,220797,220798,220799,220800,
220801,220803,220804,220806,220807,220808,220809,220810,220811,220812,220813,220814,220815,220816,220817,
220818,220819,220820,220821,220822,220823,220824,220825,220826,220827,220828,220829,220830,220831,220832,
220833,220834,220835,220836,220837,220838,220839,220840,220841,220842,220843,220844,220845,220846,220847,
220848,220849,220850,220851,220852,220853,220854,220855,220856,220857,220858,220859,220860,220861,220862,
220863,220864,220865,220866,220867,220868,220869,220870,220871,220872,220873,220874,220875,220876,220877,
220878,220879,220880,220881,220882,220883,220884,220885,220886,220887,220888,220889,220890,220891,220892,
220893,220894,220895,220896,220897,220898,220899,220900,220901,220902,220903,220904,220905,220906,220907,
220908,220909,220915,221193,221344,221369,221374,221376,221377,221378,221379,221380,221381,221382,221383,
221384,221385,221386,221387,221388,221389,221390,221391,221392,221393,221394,221395,221396,221397,221398,
221399,221400,221401,221402,221403,221404,221405,221406,221407,221408,221409,221410,221411,221412,221413,
221414,221415,221416,221417,221419,221420,221421,221422,221423,221424,221425,221426,221427,221429,221430,
221431,221432,221434,221435,221436,221437,221438,221439,221440,221441,221442,221443,221446,221447,221448,
221450,221451,221452,221453,221454,221455,221456,221457,221458,221459,221460,221462,221463,221464,221465,
221466,221467,221468,221469,223073,223074,223075,223076,223077,223078,223162,223164,223167,223169,223172,
223186,223192,223193,223194,223195,223196,223197,224004,224005,224006,224281,224282,225838,225893,227042,
227043,227044,227045,227046,227047,227048,227049,227050,227051,227052,227053,227054,227055,227056,227057,
227058,227059,227060,227061,227062,227063,227064,227065,227066,227067,227068,227069,227070,227071,227072,
227073,227074,227075,227076,227077,227078,227079,227080,227081,227082,227083,227084,227085,227086,227087,
227088,227089,227090,227091,227092,227093,227094,227095,227096,227097,227098,227099,227100,227101,227102,
227103,227104,227105,227106,227107,227108,227109,227110,227111,227112,227113,227114,227115,227116,227117,
227118,227119,227120,227121,227122,227123,227124,227125,227126,227127,227128,227129,227130,227131,227132,
227133,227134,227135,227136,227137,227138,227139,227140,227141,227142,227143,227144,227145,227146,227147,
227148,227149,227150,227151,227152,227153,227154,227155,227156,227157,227158,227159,227160,227161,227162,
227163,227164,227165,227166,227167,227168,227169,227170,227171,227172,227173,227174,227175,227176,227177,
227178,227179,227180,227181,227182,227183,227184,227185,227186,227187,227188,227189,227190,227191,227192,
227193,227194,227195,227196,227197,227198,227199,227200,227201,227202,227203,227204,227205,227206,227207,
227444,227915,227923,228172,228184,228332,228334,228410,228432,228498,228679,230002,231316,231317,231318,
231319,231320,231321,231322,231323,231324,231325,231326,231327,231328,231329,231330,231331,231332,231333,
231334,231335,231336,231337,231338,231339,231340,231341,231342,231343,231346,231347,231348,231349,231350,
231351,231352,231353,231385,231530,231531,231532,231533,231534,231535,231536,231537,231538,231539,231540,
231541,231543,231544,231545,231546,231547,231548,231549,231551,231552,231553,231554,231555,231557,231558,
231560,231561,231562,231563,231564,231565,231566,231567,231568,231569,231570,231571,231572,231573,231574,
231575,231576,231577,231578,231579,231580,231581,231582,231583,231584,231585,231586,231587,231588,231589,
231590,231591,231592,231593,231594,231595,231596,231597,231598,231599,231600,231601,231602,231603,231604,
231605,231606,231607,231608,231609,231610,231611,231612,231613,231614,231615,231616,231617,231618,231619,
231620,231621,231622,231623,231624,231626,231627,231628,231630,231631,231632,231633,231634,231635,231639,
231640,231641,231643,231645,231646,231647,231648,231649,231650,231651,231652,231653,231654,231655,231656,
231657,231658,231659,231660,231661,231662,231663,231664,231665,231666,231667,231668,231669,231670,231671,
231672,231673,231674,231675,231676,231677,231678,231679,231680,231681,231682,231683,231684,231685,231686,
231687,231688,231689,231690,231691,231692,231693,231694,231695,231696,231697,231698,231699,231700,231701,
231702,231703,231704,231705,231706,233417,233418,233419,233420,233421,233422,233423,233424,233425,233426,
233427,233428,233429,233430,233431,233432,233433,233434,233435,233436,233437,233438,233439,233440,233441,
233442,233443,233627,233628,233724,233725,233726,233727,233728,233741,233742,233743,233744,233745,233746,
233747,233748,233749,233750,233751,233752,233753,233754,233755,233756,233757,233758,233759,233760,233761,
233762,233763,233764,233765,233766,233767,233768,233769,233770,233771,233772,233773,233774,233775,233776,
233777,233778,233779,233780,233781,233782,233783,233784,233785,233786,233787,233788,233789,233790,234016,
234017,234018,234019,234020,234021,234022,234023,234024,234025,234026,234027,234028,234029,234030,234031,
234032,234033,234034,234035,234198,234199,234200,234201,234202,234436,234437,234438,234439,234440,234463,
234542,234543,234545,234546,234547,234548,234549,234550,234551,234552,234553,234554,234555,234556,234557,
234558,234559,234560,234561,234562,234563,234564,234565,234566,234567,234568,234569,234570,234571,234574,
234576,234578,234579,234580,234581,234582,234583,234584,234585,234586,234587,234588,234589,234590,234614,
234761,234964,234965,234966,234967,234968,235005,235006,235007,235008,235009,235010,235011,235012,235013,
235473,235474,235476,235477,235478,235479,235480,235481,236351,236352,237278,237279,237280,237281,237282,
237283,237284,237285,237286,237287,237288,237289,237814,237815,237817,237818,237819,237820,237821,237822,
237823,237824,237825,237826,242314,242315,242316,242317
]]):gmatch("%d+") do NO_DISENCHANT[tonumber(id)] = true end

-- Le client Forever est basé sur l'API moderne : GetItemInfo est passé dans C_Item
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Filtre de qualité de l'HDV (vert, bleu, épique) : un scan par qualité permet d'arrêter chacun au bon prix
local QUALITY_FILTER_NAMES = { [2] = "UncommonQuality", [3] = "RareQuality", [4] = "EpicQuality" }

local function QualityFilter(quality)
    local E = Enum and Enum.AuctionHouseFilter
    local name = QUALITY_FILTER_NAMES[quality]
    local id = E and name and E[name]
    return id and { id } or nil
end

-- Tâches de scan : classID 4 = Armure, 2 = Arme, par qualité si le client expose les filtres.
-- Les grandes catégories (armures et armes vertes) sont découpées par niveau requis : chaque recherche reste petite
-- (1 à 3 pages). Raison : les addons qui relisent toute la liste de l'HDV à chaque page reçue (AHPrice le fait pour
-- enregistrer les prix) traitaient sinon jusqu'à 25 000 lignes toutes les 1 à 2 secondes pendant le scan de SDE,
-- d'où des gels réguliers. Si l'HDV ignore le filtre de niveau, SDE le détecte et revient à une recherche unique.
local LEVEL_BANDS = { ["4:2"] = { 0 }, ["2:2"] = { 0 } }
for lvl = 5, 60 do table.insert(LEVEL_BANDS["4:2"], lvl) end        -- armures vertes : une tranche par niveau (≈ 1 page chacune)
for lvl = 11, 56, 5 do table.insert(LEVEL_BANDS["2:2"], lvl) end    -- armes vertes : tranches de 5 niveaux
-- la dernière tranche est ouverte (60+ / 56+) : l'HDV ramène tout niveau au-delà de 60 à 60, une tranche « 61+ » renverrait
-- donc les mêmes objets que la tranche 60
local SCAN_JOBS = {}
local function BuildScanJobs(useBands)
    for i = #SCAN_JOBS, 1, -1 do SCAN_JOBS[i] = nil end
    local classes = {
        { classID = 4, label = "armures", isWeapon = false },
        { classID = 2, label = "armes",   isWeapon = true },
    }
    local QUALITY_LABEL = { [2] = "vertes", [3] = "bleues", [4] = "épiques" }
    local hasQualityFilters = QualityFilter(2) and QualityFilter(3) and QualityFilter(4)

    for _, class in ipairs(classes) do
        if hasQualityFilters then
            for quality = 2, 4 do
                local group = class.classID .. ":" .. quality
                local bands = useBands and LEVEL_BANDS[group]
                local base = {
                    key      = group,
                    group    = group,
                    classID  = class.classID,
                    quality  = quality,
                    filters  = QualityFilter(quality),
                    isWeapon = class.isWeapon,
                    label    = class.label .. " " .. QUALITY_LABEL[quality],
                }
                if bands then
                    for b, lo in ipairs(bands) do
                        local hi = bands[b + 1] and (bands[b + 1] - 1) or 999
                        local job = {}
                        for k, v in pairs(base) do job[k] = v end
                        job.key, job.band, job.bands = group .. ":" .. lo, b, #bands
                        job.minLevel, job.maxLevel = lo, hi
                        job.label = base.label .. ((hi >= 999 and string.format(" (niv. %d+)", lo))
                            or (hi == lo and string.format(" (niv. %d)", lo)) or string.format(" (niv. %d-%d)", lo, hi))
                        table.insert(SCAN_JOBS, job)
                    end
                else
                    table.insert(SCAN_JOBS, base)
                end
            end
        else
            table.insert(SCAN_JOBS, {
                key      = class.classID .. ":all",
                group    = class.classID .. ":all",
                classID  = class.classID,
                quality  = nil,
                filters  = {},
                isWeapon = class.isWeapon,
                label    = class.label,
            })
        end
    end
    -- Les catégories qui donnent les grosses affaires en premier (épiques, bleues : 1 page chacune), les armures
    -- vertes (≈ 50 pages, rarement rentables au-dessus de quelques argents) en dernier.
    -- Puis, parmi les verts, les tranches qui ont donné des offres aux derniers passages passent devant : les
    -- affaires habituelles s'affichent dans les premières secondes. Le scan reste complet.
    local hits = (SDEDB and type(SDEDB.bandHits) == "table") and SDEDB.bandHits or {}
    for _, job in ipairs(SCAN_JOBS) do job.hit = (job.band and tonumber(hits[job.key])) or 0 end
    table.sort(SCAN_JOBS, function(a, b)
        local qa, qb = a.quality or 0, b.quality or 0
        if (qa >= 3) ~= (qb >= 3) then return qa >= 3 end
        if qa >= 3 and qa ~= qb then return qa > qb end
        if (a.hit > 0) ~= (b.hit > 0) then return a.hit > 0 end
        if a.hit ~= b.hit then return a.hit > b.hit end
        if qa ~= qb then return qa > qb end
        if a.isWeapon ~= b.isWeapon then return a.isWeapon end
        return (a.band or 0) < (b.band or 0)
    end)
end
BuildScanJobs(true)

local SORTS = {   -- tri des recherches par objet (vérification) : fonctionne en jeu
    { sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price, reverseSort = false },
}
-- Constaté en jeu (build 71427) : l'HDV Forever ignore le tri demandé pour la navigation (7 réglages testés, même ordre
-- à chaque fois). On lit donc toutes les pages ; le code d'arrêt précoce ne s'active que si une page arrive triée.

-- Composants d'enchantement (IDs Classic)
local MATS = {
    STRANGE_DUST  = 10940,
    SOUL_DUST     = 11083,
    VISION_DUST   = 11137,
    DREAM_DUST    = 11176,
    ILLUSION_DUST = 16204,
    L_MAGIC_ESS   = 10938,
    G_MAGIC_ESS   = 10939,
    L_ASTRAL_ESS  = 10998,
    G_ASTRAL_ESS  = 11082,
    L_MYSTIC_ESS  = 11134,
    G_MYSTIC_ESS  = 11135,
    L_NETHER_ESS  = 11174,
    G_NETHER_ESS  = 11175,
    L_ETERNAL_ESS = 16202,
    G_ETERNAL_ESS = 16203,
    S_GLIMMERING  = 10978,
    L_GLIMMERING  = 11084,
    S_GLOWING     = 11138,
    L_GLOWING     = 11139,
    S_RADIANT     = 11177,
    L_RADIANT     = 11178,
    S_BRILLIANT   = 14343,
    L_BRILLIANT   = 14344,
    NEXUS_CRYSTAL = 20725,
}

-- Liste ordonnée : les 24 composants sont toujours évalués
local MAT_IDS = {
    MATS.STRANGE_DUST, MATS.SOUL_DUST, MATS.VISION_DUST, MATS.DREAM_DUST, MATS.ILLUSION_DUST,
    MATS.L_MAGIC_ESS, MATS.G_MAGIC_ESS, MATS.L_ASTRAL_ESS, MATS.G_ASTRAL_ESS,
    MATS.L_MYSTIC_ESS, MATS.G_MYSTIC_ESS, MATS.L_NETHER_ESS, MATS.G_NETHER_ESS,
    MATS.L_ETERNAL_ESS, MATS.G_ETERNAL_ESS,
    MATS.S_GLIMMERING, MATS.L_GLIMMERING, MATS.S_GLOWING, MATS.L_GLOWING,
    MATS.S_RADIANT, MATS.L_RADIANT, MATS.S_BRILLIANT, MATS.L_BRILLIANT,
    MATS.NEXUS_CRYSTAL,
}

local MAT_SET = {}
for _, id in ipairs(MAT_IDS) do MAT_SET[id] = true end

-- Catégorie de l'HDV « Artisanat > Enchantement » (classID 7, sous-classe 12) : une seule requête donne le prix
-- le plus bas de tous les composants, au lieu de 24 requêtes.
local MATS_JOB = { key = "mats", classID = 7, subClassID = 12, filters = {}, label = "composants" }

-- ---------------------------------------------------------------------------
-- Tableaux de désenchantement (client Forever = données Classic)
-- Indexés par NIVEAU D'OBJET (ilvl), pas par niveau requis : c'est l'ilvl que le jeu utilise.
-- (Les guides indexés par niveau requis, ex. wow-professions.com, donnent les mêmes lignes
--  décalées de 5 : niveau requis 21-25 = ilvl 26-30, etc.)
-- Les quantités sont des fourchettes tirées uniformément (ex. 2-5 : 2, 3, 4 ou 5 avec la même chance).
-- ---------------------------------------------------------------------------

-- Probabilités { dust, essence, éclat } d'un objet VERT
local A_LOW   = { 0.80, 0.20, 0    }  -- armure ilvl 5-15
local W_LOW   = { 0.20, 0.80, 0    }  -- arme   ilvl 6-15
local A_STD   = { 0.75, 0.20, 0.05 }  -- armure, cas général
local W_STD   = { 0.20, 0.75, 0.05 }  -- arme, cas général
local W_LATE  = { 0.22, 0.75, 0.03 }  -- arme ilvl 51-65 (AHPrice, Warcraft Wiki ; DisenchantBuddy : 20/75/5, plus optimiste)
local A_2125  = { 0.75, 0.15, 0.10 }  -- armure ilvl 21-25
local W_2125  = { 0.15, 0.75, 0.10 }  -- arme   ilvl 21-25

-- Colonnes : ilvl min, ilvl max, dust ID, dust qté min, dust qté max, essence ID, essence qté min, essence qté max,
--            éclat ID (1 unité), probabilités armure, probabilités arme, [essence des ARMES si différente]
-- ARMES ilvl 21-30 sur Classic / Forever : Greater Magic Essence et non essence astrale (comportement Classic signalé
-- par les joueurs, pris en compte par DisenchantBuddy pour Forever, et constaté en jeu le 2026-12-16 : Dire Wand ilvl 26
-- -> 2x Greater Magic Essence).
-- SOURCES (aucune table officielle n'existe) : DisenchantBuddy v2.10.0 (branche Classic / Forever), AHPrice v1.34.236
-- (tables de repli « Classic Forever »), Warcraft Wiki, et les désenchantements observés en jeu. Comparaison tranche par
-- tranche par script. RÈGLE : quand les sources se contredisent, la valeur la plus basse (jamais de surévaluation).
-- Écarts tranchés ainsi : armes 21-30 Greater Magic Essence (DisenchantBuddy + observation, AHPrice dit Astral),
-- armes 51-65 22/75/3 (AHPrice + wiki), armures 51-55 Dream Dust 2-5 (AHPrice + wiki), épiques 61+ Nexus 1-2 à 50/50.
local UNCOMMON_TABLE = {
    { 61,  65, MATS.ILLUSION_DUST, 2, 5, MATS.G_ETERNAL_ESS, 2, 3, MATS.L_BRILLIANT,  A_STD,  W_LATE },
    { 56,  60, MATS.ILLUSION_DUST, 1, 2, MATS.G_ETERNAL_ESS, 1, 2, MATS.L_BRILLIANT,  A_STD,  W_LATE },
    { 51,  55, MATS.DREAM_DUST,    2, 5, MATS.L_ETERNAL_ESS, 1, 2, MATS.S_BRILLIANT,  A_STD,  W_LATE },
    { 46,  50, MATS.DREAM_DUST,    1, 2, MATS.G_NETHER_ESS,  1, 2, MATS.L_RADIANT,    A_STD,  W_STD  },
    { 41,  45, MATS.VISION_DUST,   2, 5, MATS.L_NETHER_ESS,  1, 2, MATS.S_RADIANT,    A_STD,  W_STD  },
    { 36,  40, MATS.VISION_DUST,   1, 2, MATS.G_MYSTIC_ESS,  1, 2, MATS.L_GLOWING,    A_STD,  W_STD  },
    { 31,  35, MATS.SOUL_DUST,     2, 5, MATS.L_MYSTIC_ESS,  1, 2, MATS.S_GLOWING,    A_STD,  W_STD  },
    { 26,  30, MATS.SOUL_DUST,     1, 2, MATS.G_ASTRAL_ESS,  1, 2, MATS.L_GLIMMERING, A_STD,  W_STD,  MATS.G_MAGIC_ESS },
    { 21,  25, MATS.STRANGE_DUST,  4, 6, MATS.L_ASTRAL_ESS,  1, 2, MATS.S_GLIMMERING, A_2125, W_2125, MATS.G_MAGIC_ESS },
    { 16,  20, MATS.STRANGE_DUST,  2, 3, MATS.G_MAGIC_ESS,   1, 2, MATS.S_GLIMMERING, A_STD,  W_STD  },
    {  1,  15, MATS.STRANGE_DUST,  1, 2, MATS.L_MAGIC_ESS,   1, 2, nil,               A_LOW,  W_LOW  },
}

-- OBJETS BLEUS : 1 éclat ; le cristal du Nexus n'apparaît qu'à 0,5 % (ilvl 56+) : issue rare, jamais comptée au-dessus
-- de l'éclat (Bonus.Cap)
-- Colonnes : ilvl min, ilvl max, éclat ID, cristal ID (optionnel), probabilité du cristal
local RARE_TABLE = {
    { 56,  86, MATS.L_BRILLIANT,  MATS.NEXUS_CRYSTAL, 0.005 },   -- 66-86 : propre à Classic / Forever (DisenchantBuddy)
    { 51,  55, MATS.S_BRILLIANT,  nil,                0     },
    { 46,  50, MATS.L_RADIANT,    nil,                0     },
    { 41,  45, MATS.S_RADIANT,    nil,                0     },
    { 36,  40, MATS.L_GLOWING,    nil,                0     },
    { 31,  35, MATS.S_GLOWING,    nil,                0     },
    { 26,  30, MATS.L_GLIMMERING, nil,                0     },
    {  1,  25, MATS.S_GLIMMERING, nil,                0     },
}

-- LIMITES : au-delà des tranches de DisenchantBuddy pour Forever (vertes jusqu'à 65, bleus jusqu'à 86, épiques jusqu'à 92),
-- le résultat n'est pas connu. Ces objets ne sont pas évalués, donc jamais proposés.
-- OBJETS ÉPIQUES : 100 % le lot indiqué (2-4 éclats jusqu'à l'ilvl 55, puis cristal(s) du Nexus)
-- Colonnes : ilvl min, ilvl max, objet ID, quantité min, quantité max, [probabilité de chaque quantité si non uniforme]
local EPIC_TABLE = {
    { 61,  92, MATS.NEXUS_CRYSTAL, 1, 2 },   -- 1 ou 2 cristaux à chances égales (AHPrice, Warcraft Wiki ;
                                             -- DisenchantBuddy : 33 % / 67 %, plus optimiste)
    { 56,  60, MATS.NEXUS_CRYSTAL, 1, 1 },
    { 51,  55, MATS.S_BRILLIANT,   2, 4 },
    { 46,  50, MATS.L_RADIANT,     2, 4 },
    {  1,  45, MATS.S_RADIANT,     2, 4 },
}

SDEDB = SDEDB or {}

-- ---------------------------------------------------------------------------
-- État
-- ---------------------------------------------------------------------------
local ui, statusText, selectedText, buyBtn, content
local rows = {}
local lotsByJob, matPrices, matQty = {}, {}, {}
-- Pont vers AHPrice (voir la section « AHPrice » plus bas). used / rejected : objets concernés, par scan.
local AHP = { MIN_EVENTS = 10, cache = {}, personal = nil, used = {}, rejected = {}, priceFn = nil, refSource = {} }
local matRef, matAlert = {}, {}           -- médiane des visites précédentes / composants dont le prix s'écarte de plus de 25 %
local nearMiss = {}                       -- les 5 lots refusés les plus proches d'être rentables (/sde debug)
local scanMinProfit = nil                 -- gain minimum en vigueur au dernier scan (catégories sautées selon lui)
local profitFields = {}                   -- champs or / argent / cuivre du réglage « Gain min » de la fenêtre
local qualityChecks = {}                  -- cases Vert / Bleu / Violet
-- barre de progression : étape (mats, browse, info, verify, done), annonce vérifiée / total, début
local progress = { phase = "idle", idx = 0, total = 0, startedAt = nil }
local candidates, verified = {}, {}   -- candidats (prix lu en navigation) / offres vérifiées avec prix d'achat immédiat
local matsSource = "-"                -- "catégorie" ou "un par un (secours)" (informatif, /sde debug)
local ahOpen, scanning = false, false
local pending = nil                   -- attente de réponse de l'HDV : { kind, key, onDone }
local queue, flushScheduled = {}, false
local throttledSince = nil
local timers = {}
local selectedDeal, selectedAuction = nil, nil
local lastBought = nil                -- dernier achat confirmé { key, price } : rachat direct au même prix
local queryDeal = nil                 -- offre en cours de recherche (vérification ou sélection)
local verifyToken = 0                 -- change à chaque (ré)initialisation : annule les attentes périmées
local purchase = nil                  -- achat envoyé, en attente de confirmation de l'HDV
-- priorité aux achats : holdUntil = pause des lectures (scan, vérifications) ; lastSend = dernier envoi d'une
-- lecture ; late = achat expiré dont la confirmation peut encore arriver ; lastBuyAt = dernier PlaceBid
-- HOLD = secondes de pause des lectures quand une ligne est sélectionnée pendant le scan ; BUSY = une lecture
-- « en cours » depuis plus longtemps est considérée comme perdue (l'achat part quand même)
local buyCtl = { holdUntil = 0, lastSend = 0, late = nil, lastBuyAt = -100, waitReady = 0, HOLD = 4, BUSY = 1.5, own = false }
-- Exécute une requête HDV de SDE en la marquant comme la sienne (voir « Recherches des autres addons »)
function buyCtl.Own(fn)
    buyCtl.own = true
    local ok, err = pcall(fn)
    buyCtl.own = false
    if not ok then error(err, 0) end
end
local requestedItems = {}
-- Journal court (300 lignes max) affiché dans la fenêtre /sde debug, copiable
local debugLog = {}
local function Log(text)
    debugLog[#debugLog + 1] = string.format("[%7.1f] %s", GetTime() % 100000, (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
    if #debugLog > 300 then table.remove(debugLog, 1) end
end

local stats = { qualityMismatch = 0, pagesCapped = 0, timeouts = 0, earlyStops = 0, unsorted = 0, ilvlMismatch = 0, ilvlChecked = 0, noInfo = 0, seconds = 0, startedAt = nil }

-- ---------------------------------------------------------------------------
-- Outils
-- ---------------------------------------------------------------------------
-- Qualités scannées et affichées (cases Vert / Bleu / Violet) ; nil (pas de filtre de qualité côté client) = oui
local function QualityOn(quality)
    if not quality then return true end
    return not (type(SDEDB.qualities) == "table" and SDEDB.qualities[quality] == false)
end

local function GetMinProfit()
    local value = tonumber(SDEDB.minProfit)
    if not value or value < 0 then return DEFAULT_MIN_PROFIT end
    return value
end

-- Les prix de l'API peuvent être des BigUInteger : on les convertit en nombre de cuivre
local function ToCopper(value)
    if value == nil then return 0 end
    return tonumber(value) or tonumber(tostring(value)) or 0
end

local function KeyString(itemKey)
    return table.concat({
        itemKey.itemID or 0,
        itemKey.itemLevel or 0,
        itemKey.itemSuffix or 0,
        itemKey.battlePetSpeciesID or 0,
    }, ":")
end

local function CountKeys(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function FormatMoney(copper)
    if not copper or copper <= 0 then return "0c" end
    local total = math.floor(copper + 0.5)
    local g = math.floor(total / 10000)
    local s = math.floor((total % 10000) / 100)
    local c = total % 100
    if g > 0 then
        return string.format("|cffffd700%dg|r |cffc7c7cf%ds|r", g, s)
    elseif s > 0 then
        return string.format("|cffc7c7cf%ds|r |cffeda55f%dc|r", s, c)
    end
    return string.format("|cffeda55f%dc|r", c)
end

-- Habillage Blizzard : cadre « ButtonFrameTemplate » (celui de l'HDV : barre de titre, portrait, fond encadré).
-- Si le modèle manque sur le client, on revient à un cadre simple (rien ne casse).
local Skin = {}
function Skin.TryFrame(kind, name, parent, template)
    local ok, f = pcall(CreateFrame, kind, name, parent, template)
    if ok and f then return f end
    return nil
end
-- Pièces d'or / argent / cuivre en icônes, comme l'interface Blizzard
Skin.GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
Skin.SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
Skin.COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
function Skin.Coins(copper)
    local total = math.floor((copper or 0) + 0.5)
    if total <= 0 then return "0" .. Skin.COPPER end
    local g, sv, c = math.floor(total / 10000), math.floor((total % 10000) / 100), total % 100
    if g > 0 then
        local gs = BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)
        return string.format("%s%s %02d%s", gs, Skin.GOLD, sv, Skin.SILVER)
    elseif sv > 0 then
        return string.format("%d%s %02d%s", sv, Skin.SILVER, c, Skin.COPPER)
    end
    return string.format("%d%s", c, Skin.COPPER)
end
function Skin.Signed(copper)
    if copper < 0 then return "|cffff4040−|r" .. Skin.Coins(-copper) end
    return "|cff40ff40+|r" .. Skin.Coins(copper)
end
function Skin.Number(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- "50", "50c", "1s", "2.5g" -> cuivre (nil si illisible)
local function ParseMoney(text)
    local num, unit = tostring(text or ""):lower():match("^%s*(%d+%.?%d*)%s*([gsc]?)%s*$")
    num = tonumber(num)
    if not num then return nil end
    local mult = (unit == "g" and 10000) or (unit == "s" and 100) or 1
    return math.floor(num * mult + 0.5)
end

local function Now()
    if GetServerTime then return GetServerTime() end
    return time and time() or 0
end

local function Median(values)
    local n = #values
    if n == 0 then return nil end
    local s = {}
    for i = 1, n do s[i] = values[i] end
    table.sort(s)
    if n % 2 == 1 then return s[(n + 1) / 2] end
    return (s[n / 2] + s[n / 2 + 1]) / 2
end

-- Prix de référence = médiane des visites PRÉCÉDENTES (calculée avant d'enregistrer le scan en cours, pour qu'un
-- pic de prix ne puisse pas s'y glisser). Signale aussi les composants qui s'écartent de plus de 25 %.
-- Avec AHPrice : sa valeur de référence (True Value) compte aussi ; on garde la plus basse des deux. Sur un
-- ordinateur où SDE n'a encore aucun historique, celle d'AHPrice sert dès le premier scan.
local function ComputeMatRefs()
    matRef, matAlert, AHP.refSource = {}, {}, {}
    local hist = type(SDEDB.matHist) == "table" and SDEDB.matHist or {}
    for matID in pairs(MAT_SET) do
        local list = hist[matID]
        local ref = (type(list) == "table" and #list >= MAT_HIST_MIN) and Median(list) or nil
        local tv = AHP.TrueValue(matID)
        if tv and (not ref or ref <= 0 or tv < ref) then ref = tv; AHP.refSource[matID] = "AHPrice" end
        if ref and ref > 0 then
            matRef[matID] = ref
            local seen = matPrices[matID]
            if seen and seen > 0 and math.abs(seen / ref - 1) > MAT_ANOMALY then
                matAlert[matID] = seen / ref - 1
            end
        end
    end
end

-- Ajoute le scan en cours à l'historique (une seule entrée pour deux scans à moins de 10 minutes)
local function RecordMatHistory()
    if CountKeys(matPrices) < MIN_MATS_FROM_BROWSE then return end
    SDEDB.matHist = SDEDB.matHist or {}
    local now = Now()
    local replace = SDEDB.matHistT and (now - SDEDB.matHistT) < MAT_HIST_GAP
    for matID, price in pairs(matPrices) do
        if price > 0 then
            local list = SDEDB.matHist[matID]
            if type(list) ~= "table" then list = {}; SDEDB.matHist[matID] = list end
            if replace and #list > 0 then list[#list] = price else list[#list + 1] = price end
            while #list > MAT_HIST_MAX do table.remove(list, 1) end
        end
    end
    SDEDB.matHistT = now
end

-- Nombre de visites gardées pour le composant qui en a le plus
local function HistoryDepth()
    local n = 0
    if type(SDEDB.matHist) == "table" then
        for _, list in pairs(SDEDB.matHist) do
            if type(list) == "table" and #list > n then n = #list end
        end
    end
    return n
end

-- Retourne (prix retenu, prixFragile, prixPlafonné). Un composant jamais vu à l'HDV vaut 0 : l'objet n'est alors pas évalué.
-- Un prix courant très au-dessus de la médiane des visites précédentes est ramené à 110 % de cette médiane.
-- Un composant proposé en très petite quantité voit son prix réduit (FRAGILE_HAIRCUT) et l'offre est marquée « ~ ».
-- Infobulle (Tip.history) : sans passage à l'HDV depuis la connexion, prix médian des dernières visites enregistrées.
-- Jamais utilisé pour le scan ni pour un achat.
local Tip = { history = false }
function Tip.HistoryMedian(matID)
    local list = type(SDEDB) == "table" and type(SDEDB.matHist) == "table" and SDEDB.matHist[matID]
    if type(list) ~= "table" or #list == 0 then return nil end
    local sorted = {}
    for i, v in ipairs(list) do sorted[i] = tonumber(v) or 0 end
    table.sort(sorted)
    local n = #sorted
    return (n % 2 == 1) and sorted[(n + 1) / 2] or (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

local function GetMatPrice(matID)
    local seen = matPrices[matID]
    if (not seen or seen <= 0) and Tip.history then seen = Tip.HistoryMedian(matID) end
    if not seen or seen <= 0 then return 0, false, false end
    local capped = false
    local ref = matRef[matID]
    if ref and ref > 0 and seen > ref * MAT_SPIKE_TOLERANCE then
        seen = ref * MAT_SPIKE_TOLERANCE
        capped = true
    end
    local qty = matQty[matID]
    if qty and qty > 0 and qty < FRAGILE_QTY then return seen * FRAGILE_HAIRCUT, true, capped end
    return seen, false, capped
end

local function FindRow(tbl, ilvl)
    for _, row in ipairs(tbl) do
        if ilvl >= row[1] and ilvl <= row[2] then return row end
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- Calcul du désenchantement : liste d'issues { p = probabilité, v = valeur brute }
-- ---------------------------------------------------------------------------
local function AddRange(list, prob, price, qMin, qMax, matID, bonus)
    if prob <= 0 or price <= 0 then return end
    local n = qMax - qMin + 1
    for q = qMin, qMax do
        list[#list + 1] = { p = prob / n, v = price * q, id = matID, q = q, bonus = bonus or nil }
    end
end

-- Issues rares (« bonus » : chance de 10 % ou moins, comme le cristal du Nexus à 0,5 % des bleus ou l'éclat à 3-10 %
-- des verts) : elles peuvent baisser la valeur, jamais l'augmenter. Leur valeur est ramenée au plus à la moyenne des
-- issues courantes : un objet n'est jamais « rentable » grâce à un tirage qui n'arrive qu'une fois sur 10 ou sur 200.
-- (AHPrice et DisenchantBuddy affichent l'espérance brute, gros lots compris : ce sont des outils d'information.)
local Bonus = { MAX_P = 0.10 }
function Bonus.Cap(list)
    local pc, vc = 0, 0
    for _, o in ipairs(list) do
        if not o.bonus then pc, vc = pc + o.p, vc + o.p * o.v end
    end
    if pc <= 0 then return end
    local mean = vc / pc
    for _, o in ipairs(list) do
        if o.bonus and o.v > mean then o.raw, o.v = o.v, mean end
    end
end

-- Retourne (issues, utiliseUnPrixFragile) ou nil si l'objet n'est pas évaluable
local function Outcomes(quality, ilvl, isWeapon)
    local list, fragile = {}, false

    local function price(id)
        local p, fb = GetMatPrice(id)
        if fb then fragile = true end
        return p
    end

    if quality == 4 then
        local row = FindRow(EPIC_TABLE, ilvl)
        if not row then return nil end
        local p = price(row[3])
        if p <= 0 then return nil end
        if row[6] then
            for i, w in ipairs(row[6]) do AddRange(list, w, p, row[4] + i - 1, row[4] + i - 1, row[3]) end
        else
            AddRange(list, 1, p, row[4], row[5], row[3])
        end

    elseif quality == 3 then
        local row = FindRow(RARE_TABLE, ilvl)
        if not row then return nil end
        local pShard = price(row[3])
        if pShard <= 0 then return nil end
        -- cristal du Nexus (0,5 %, ilvl 56+) : issue bonus, plafonnée à la valeur de l'éclat (Bonus.Cap)
        local prob = row[5] or 0
        local pCryst = (row[4] and prob > 0) and GetMatPrice(row[4]) or 0
        if pCryst > 0 then
            AddRange(list, 1 - prob, pShard, 1, 1, row[3])
            AddRange(list, prob, pCryst, 1, 1, row[4], true)
        else
            AddRange(list, 1, pShard, 1, 1, row[3])
        end

    elseif quality == 2 then
        local row = FindRow(UNCOMMON_TABLE, ilvl)
        if not row then return nil end
        local essID = (isWeapon and row[12]) or row[6]       -- armes 21-30 : essence propre aux armes
        local pDust, pEss = price(row[3]), price(essID)
        if pDust <= 0 or pEss <= 0 then return nil end
        local odds = isWeapon and row[11] or row[10]
        AddRange(list, odds[1], pDust, row[4], row[5], row[3])
        AddRange(list, odds[2], pEss, row[7], row[8], essID)
        if row[9] and odds[3] > 0 then
            local pShard = price(row[9])
            if pShard <= 0 then return nil end
            AddRange(list, odds[3], pShard, 1, 1, row[9], odds[3] <= Bonus.MAX_P)
        end

    else
        return nil
    end

    if #list == 0 then return nil end
    Bonus.Cap(list)
    return list, fragile
end

-- (valeur espérée nette, pire cas net), net de frais HDV
local function Summarize(outcomes)
    local ev, worst = 0, nil
    for _, o in ipairs(outcomes) do
        ev = ev + o.p * o.v
        if not worst or o.v < worst then worst = o.v end
    end
    return ev * AH_CUT, (worst or 0) * AH_CUT
end

-- Probabilité que le désenchantement rapporte (net) moins que le prix d'achat
local function LossRisk(outcomes, price)
    local risk = 0
    for _, o in ipairs(outcomes) do
        if o.v * AH_CUT < price then risk = risk + o.p end
    end
    return math.min(1, risk)
end

-- ---------------------------------------------------------------------------
-- AHPrice (si chargé) : désenchantements RÉELLEMENT observés, objet par objet.
--   AHPriceExpected.disenchants[itemID] = "n|matID:tirages:quantitéTotale:min:max,..." (données de la communauté,
--   fournies par l'application de bureau d'AHPrice), complété par AHPriceDB.disenchants (vos propres
--   désenchantements, enregistrés après la date AHPriceExpected.disenchantAt). Format lu dans AHPrice 1.34.236.
-- Règle de SDE : la valeur observée ne sert qu'à BAISSER la valeur de la table (jamais à l'augmenter), et seulement
-- à partir de AHP.MIN_EVENTS désenchantements. Sans AHPrice, rien ne change.
-- ---------------------------------------------------------------------------

-- Valeur de référence d'AHPrice pour un composant (cuivre par unité), ou nil.
-- Interface publique d'AHPrice pour les autres addons (Core/API.lua, 1.34.236) : AHPriceAPI.GetTrueValue(itemID) =
-- True Value de votre royaume et faction (médiane pondérée, une voix par heure, demi-vie d'un jour, marchés vides et
-- prix appâts écartés ; à défaut, sa moyenne de marché). Sans AHPrice : nil, SDE garde son propre historique.
-- AHP.priceFn ne sert qu'aux tests. Toute valeur absurde ou erreur est ignorée.
function AHP.PriceFn()
    if AHP.priceFn then return AHP.priceFn end
    local api = type(AHPriceAPI) == "table" and AHPriceAPI
    return api and type(api.GetTrueValue) == "function" and api.GetTrueValue or nil
end

function AHP.TrueValue(matID)
    local fn = AHP.PriceFn()
    if not fn then return nil end
    local ok, v = pcall(fn, matID)
    v = ok and tonumber(v) or nil
    if v and v >= 1 and v < 1e9 then return v end
    return nil
end

-- Diagnostic « /sde ahprice » : ce qu'AHPrice expose en jeu (variables globales, structure de ses données, exemple
-- pour la Strange Dust 10940 et le Large Brilliant Shard 14344). Sert à brancher AHP.priceFn sans rien deviner.
function AHP.Dump()
    local out, budget = {}, 12000
    local function add(line) if budget > 0 then out[#out + 1] = line; budget = budget - #line end end
    local function ser(v, depth)
        local t = type(v)
        if t == "string" then return string.format("%q", v:sub(1, 120)) end
        if t ~= "table" then return tostring(v) end
        if depth <= 0 then return "{...}" end
        local parts, n = {}, 0
        for k, x in pairs(v) do
            n = n + 1
            if n > 12 then parts[#parts + 1] = "..."; break end
            parts[#parts + 1] = tostring(k) .. "=" .. ser(x, depth - 1)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    local function keys(tbl, max)
        local parts, n = {}, 0
        for k, x in pairs(tbl) do
            n = n + 1
            if n <= max then parts[#parts + 1] = tostring(k) .. ":" .. type(x) end
        end
        return table.concat(parts, " ") .. (n > max and (" ... (" .. n .. " clés)") or "")
    end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("AHPrice")
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("AHPrice", "Version")
    add(string.format("=== SDE : diagnostic AHPrice (SDE %s) ===", tostring(C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("sde", "Version"))))
    add("AHPrice chargé : " .. tostring(loaded) .. " | version " .. tostring(version) .. " | royaume " .. tostring(GetRealmName and GetRealmName())
        .. " | faction " .. tostring(UnitFactionGroup and UnitFactionGroup("player")))
    add("--- variables globales AHPrice* ---")
    for name, v in pairs(_G) do
        if type(name) == "string" and name:find("^AHPrice") then
            if type(v) == "table" then add(name .. " = table : " .. keys(v, 40))
            else add(name .. " = " .. type(v)) end
        end
    end
    local function sample(label, tbl, depth)
        if type(tbl) ~= "table" then return end
        for k, x in pairs(tbl) do
            local ks = tostring(k)
            if ks == "10940" or ks == "14344" or ks:find("^10940[:%-_]") or ks:find("^14344[:%-_]") then
                add(label .. "[" .. ks .. "] = " .. ser(x, depth))
            end
        end
    end
    if type(AHPriceDB) == "table" then
        add("--- AHPriceDB ---")
        if type(AHPriceDB.realms) == "table" then
            add("realms : " .. keys(AHPriceDB.realms, 10))
            for rk, bucket in pairs(AHPriceDB.realms) do
                if type(bucket) == "table" then
                    add("realms[" .. tostring(rk) .. "] : " .. keys(bucket, 6))
                    local n = 0
                    for k, x in pairs(bucket) do
                        n = n + 1
                        if n > 2 then break end
                        add("  exemple [" .. tostring(k) .. "] = " .. ser(x, 3))
                    end
                    sample("  realms[" .. tostring(rk) .. "]", bucket, 4)
                end
            end
        end
    end
    if type(AHPriceExpected) == "table" then
        add("--- AHPriceExpected ---")
        for k, x in pairs(AHPriceExpected) do
            if type(x) == "table" then
                add(tostring(k) .. " : " .. keys(x, 6))
                sample("  " .. tostring(k), x, 3)
                for rk, sub in pairs(x) do
                    if type(sub) == "table" then sample("  " .. tostring(k) .. "[" .. tostring(rk) .. "]", sub, 3) end
                end
            else
                add(tostring(k) .. " = " .. ser(x, 1))
            end
        end
    end
    add("--- fin ---")
    return table.concat(out, "\n")
end

function AHP.Reset()
    AHP.cache, AHP.personal, AHP.used, AHP.rejected = {}, nil, {}, {}
end

-- Index de vos désenchantements par objet (construit une fois par scan)
function AHP.Personal()
    if AHP.personal then return AHP.personal end
    local idx = {}
    local list = type(AHPriceDB) == "table" and AHPriceDB.disenchants
    local cutoff = type(AHPriceExpected) == "table" and tonumber(AHPriceExpected.disenchantAt) or 0
    if type(list) == "table" then
        for i = 1, #list do
            local r = list[i]
            local id = type(r) == "table" and tonumber(r.itemID)
            if id and type(r.results) == "table" and #r.results > 0 and (cutoff == 0 or (tonumber(r.t) or 0) > cutoff) then
                idx[id] = idx[id] or {}
                table.insert(idx[id], r.results)
            end
        end
    end
    AHP.personal = idx
    return idx
end

-- (événements, { [matID] = { hits, qtyTotal, min, max } }) ou nil
function AHP.Observed(itemID)
    local c = AHP.cache[itemID]
    if c ~= nil then return c and c[1], c and c[2] end
    local events, mats = 0, {}
    local raw = type(AHPriceExpected) == "table" and type(AHPriceExpected.disenchants) == "table"
        and AHPriceExpected.disenchants[itemID]
    if type(raw) == "string" then
        local n, rest = raw:match("^(%d+)|(.+)$")
        if n then
            events = tonumber(n)
            for mid, h, qt, mn, mx in rest:gmatch("(%d+):(%d+):(%d+):(%d+):(%d+)") do
                mats[tonumber(mid)] = { tonumber(h), tonumber(qt), tonumber(mn), tonumber(mx) }
            end
        end
    end
    for _, results in ipairs(AHP.Personal()[itemID] or {}) do
        events = events + 1
        local seen = {}
        for _, res in ipairs(results) do
            local mid = tonumber(res.itemID)
            if mid then seen[mid] = (seen[mid] or 0) + math.max(1, math.floor(tonumber(res.qty) or 1)) end
        end
        for mid, q in pairs(seen) do
            local m = mats[mid] or { 0, 0, q, q }
            m[1], m[2], m[3], m[4] = m[1] + 1, m[2] + q, math.min(m[3], q), math.max(m[4], q)
            mats[mid] = m
        end
    end
    if events < AHP.MIN_EVENTS or next(mats) == nil then
        AHP.cache[itemID] = false
        return nil
    end
    AHP.cache[itemID] = { events, mats }
    return events, mats
end

-- Issues observées au prix actuel des composants (même forme que Outcomes) ; un composant sans prix compte 0
function AHP.Outcomes(events, mats)
    local list = {}
    for mid, m in pairs(mats) do
        local hits, qt = m[1], m[2]
        if hits > 0 then
            local p = hits / events
            local avgQ = qt / hits
            local price = MAT_SET[mid] and GetMatPrice(mid) or 0
            list[#list + 1] = { p = p, v = price * avgQ, id = mid, q = math.floor(avgQ + 0.5), qMin = m[3], qMax = m[4],
                bonus = (p <= Bonus.MAX_P) or nil }
        end
    end
    Bonus.Cap(list)
    return list
end

-- Concentration : (composant dont dépend le plus la valeur espérée, part de cette valeur entre 0 et 1)
local function Exposure(outcomes)
    local byMat, total = {}, 0
    for _, o in ipairs(outcomes) do
        local w = o.p * o.v
        total = total + w
        if o.id then byMat[o.id] = (byMat[o.id] or 0) + w end
    end
    local bestID, bestW = nil, 0
    for id, w in pairs(byMat) do
        if w > bestW then bestID, bestW = id, w end
    end
    if not bestID or total <= 0 then return nil, 0 end
    return bestID, bestW / total
end

-- Texte de concentration affiché à la sélection : composant dominant et part de votre or engagée
local function ExposureText(deal, price)
    local id, share = Exposure(deal.outcomes)
    local parts = {}
    if id then
        local name = GetItemInfo and GetItemInfo(id)
        local txt = string.format("%d %% de la valeur : %s", math.floor(share * 100 + 0.5), name or ("composant n° " .. id))
        local qty = matQty[id]
        if qty and qty > 0 then txt = txt .. string.format(" (%d en vente)", qty) end
        local _, _, capped = GetMatPrice(id)
        if capped then txt = txt .. " |cffff8800cours plafonné|r" end
        parts[#parts + 1] = txt
    end
    local money = GetMoney and tonumber(GetMoney()) or 0
    if money > 0 and price and price > 0 then
        parts[#parts + 1] = string.format("%d %% de votre or", math.floor(price / money * 100 + 0.5))
    end
    if #parts == 0 then return "" end
    return " | " .. table.concat(parts, " | ")
end

-- Valeur nette espérée maximale qu'un objet de cette tâche peut avoir avec les prix de composants actuels.
-- Au-dessus de ce prix d'achat, aucun objet de la tâche ne peut être rentable : on arrête de lire les pages.
local function JobCeiling(job)
    local best = 0
    for quality = 2, 4 do
        if not job.quality or job.quality == quality then
            local tbl = (quality == 2 and UNCOMMON_TABLE) or (quality == 3 and RARE_TABLE) or EPIC_TABLE
            for _, row in ipairs(tbl) do
                local list = Outcomes(quality, row[1], job.isWeapon)
                if list then
                    local ev = Summarize(list)
                    if ev > best then best = ev end
                end
            end
        end
    end
    return best
end

-- ---------------------------------------------------------------------------
-- Mécanique de requêtes
-- ---------------------------------------------------------------------------
-- Minuteur simple basé sur OnUpdate
local function After(delay, fn)
    table.insert(timers, { remaining = delay, fn = fn })
end

-- Résout l'attente courante une seule fois (réponse ou délai dépassé)
local function Resolve(p, value)
    if pending ~= p then return end
    pending = nil
    p.onDone(value)
end

local function Expect(kind, key, onDone, timeout)
    local p = { kind = kind, key = key, onDone = onDone }
    pending = p
    After(timeout or BROWSE_TIMEOUT, function()
        if pending == p then
            stats.timeouts = stats.timeouts + 1
            Log("expiration: " .. tostring(p.kind) .. " " .. tostring(p.key))
        end
        Resolve(p, nil)
    end)
end

local function Answer(kind, key, read)
    if pending and pending.kind == kind and pending.key == key then
        Resolve(pending, read())
    end
end

local SendWhenReady

local function FlushQueue()
    local fns = queue
    queue = {}
    for _, fn in ipairs(fns) do
        SendWhenReady(fn)
    end
end

local function ScheduleFlush()
    if flushScheduled then return end
    flushScheduled = true
    After(QUEUE_RETRY, function()
        flushScheduled = false
        FlushQueue()
    end)
end

-- Envoie une requête seulement quand l'HDV n'est pas throttlé.
-- Si le throttle reste bloqué trop longtemps, on envoie quand même : l'étape expirera proprement
-- au pire, au lieu de geler le scan indéfiniment.
SendWhenReady = function(fn)
    -- achat en attente, ou ligne sélectionnée pendant le scan : l'HDV est laissé libre pour l'achat
    if purchase or GetTime() < buyCtl.holdUntil then
        table.insert(queue, fn)
        ScheduleFlush()
        return
    end
    if C_AuctionHouse.IsThrottledMessageSystemReady() then
        throttledSince = nil
        buyCtl.lastSend = GetTime()
        buyCtl.Own(fn)
        return
    end

    throttledSince = throttledSince or GetTime()
    if GetTime() - throttledSince > THROTTLE_MAX_WAIT then
        throttledSince = nil
        buyCtl.lastSend = GetTime()
        buyCtl.Own(fn)
    else
        table.insert(queue, fn)
        ScheduleFlush()
    end
end

local function SetStatus(text)
    -- une ligne par annonce vérifiée n'apprend rien : seuls les autres statuts vont au journal
    local t = tostring(text)
    if not (t:find("^Vérification des offres") or t:find("^Revérification %d")) then Log("statut: " .. tostring(text)) end
    if statusText then statusText:SetText(text) end
end

local function RequestItemInfo(itemID)
    if requestedItems[itemID] then return end
    requestedItems[itemID] = true
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    end
end

-- Composant lu par recherche (secours) : (prix unitaire le plus bas, quantité totale proposée)
local function ReadCheapestCommodity(itemID)
    local count = C_AuctionHouse.GetNumCommoditySearchResults(itemID)
    if count == 0 then return nil end

    local lowest, qty = nil, 0
    for i = 1, count do
        local info = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if info then
            local unitPrice = ToCopper(info.unitPrice)
            if unitPrice > 0 and (not lowest or unitPrice < lowest) then lowest = unitPrice end
            qty = qty + (tonumber(info.quantity) or 1)
        end
    end

    if not lowest then return nil end
    return { price = lowest, qty = qty }
end

-- Lit les résultats de navigation (un lot par objet, avec son prix minimal).
-- Sur « ajout », l'événement transporte SEULEMENT les nouvelles lignes (added) : on les lit directement, au lieu de
-- rappeler GetBrowseResults() qui recopie toute la liste cumulée à chaque page (des centaines de milliers de tables
-- jetables sur un scan complet). GetBrowseResults ne sert qu'à la première page d'une requête, ou en secours.
local function ReadBrowseEntries(job, isAdded, added)
    if not isAdded or not job.acc then job.acc = {} end
    local acc = job.acc
    local results, first
    if isAdded and type(added) == "table" then
        results, first = added, 1
        stats.browseAdded = (stats.browseAdded or 0) + 1
    else
        results = C_AuctionHouse.GetBrowseResults() or {}
        first = #acc + 1
        stats.browseFull = (stats.browseFull or 0) + 1
    end
    for i = first, #results do
        local info = results[i]
        if info and info.itemKey and info.itemKey.itemID then
            acc[#acc + 1] = {
                quality  = job.quality,
                itemKey  = info.itemKey,
                key      = KeyString(info.itemKey),
                price    = ToCopper(info.minPrice),
                qty      = tonumber(info.totalQuantity),
                isWeapon = job.isWeapon,
            }
        else
            acc[#acc + 1] = { itemKey = { itemID = 0 }, key = "0", price = 0 }   -- garde l'alignement avec la liste
        end
    end
    return acc
end

-- Meilleure annonce AVEC prix d'achat immédiat sous le seuil de l'offre (les enchères sans achat immédiat sont ignorées)
local function ReadBestAuction(deal)
    if not deal then return nil end
    local best, count = nil, 0
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(deal.itemKey) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(deal.itemKey, i)
        local buyout = info and ToCopper(info.buyoutAmount) or 0
        -- jamais sa propre annonce (achat refusé par l'HDV) ni un lot de plusieurs objets (prix non unitaire)
        local own = info and (info.containsOwnerItem or info.containsAccountItem)
        local multi = info and info.quantity and info.quantity > 1
        if buyout > 0 and buyout < deal.maxBuyout and not own and not multi then
            count = count + 1
            if not best or buyout < best.buyout then
                best = { auctionID = info.auctionID, buyout = buyout }
            end
        end
    end
    if best then best.count = count end
    return best
end

local function CountLots()
    local n = 0
    for _, list in pairs(lotsByJob) do
        n = n + #list
    end
    return n
end

local function IsSortedAscending(entries)
    for i = 2, #entries do
        if entries[i].price < entries[i - 1].price then return false end
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Offres
-- ---------------------------------------------------------------------------
-- Applique un prix d'achat à une offre : gain brut, gain net, % de marge, risque, score.
-- Retourne true si l'offre reste rentable (prix sous le seuil, gain net au-dessus du minimum).
local function ApplyPrice(deal, price)
    deal.buyout = price
    deal.net    = deal.evNet - price
    deal.gross  = deal.evNet / AH_CUT - price
    deal.risk   = LossRisk(deal.outcomes, price)
    deal.score  = deal.net * (1 - deal.risk)
    return price > 0 and price < deal.maxBuyout and deal.net >= GetMinProfit()
end

local function CompareDeals(a, b)
    -- ordre par défaut (et ordre de vérification) : gain net moyen pondéré par le risque, net x (1 - risque)
    if a.score ~= b.score then return a.score > b.score end
    return a.key < b.key
end

-- Candidats rentables d'après le prix lu en navigation (sans appel réseau).
-- Retourne (liste triée, nombre d'objets dont les infos ne sont pas encore chargées).
local function BuildCandidates(onlyJobKey)
    local deals, missing = {}, 0
    local mult = 1 - MARGIN_PCT / 100
    local minProfit = GetMinProfit()
    local calcCache = {}
    nearMiss = {}
    stats.ilvlMismatch, stats.ilvlChecked, stats.qualityMismatch, stats.noDE, stats.classMismatch = 0, 0, 0, 0, 0

    -- Pré-filtre SANS infos d'objets : la qualité vient de la catégorie scannée, le niveau de l'annonce (itemKey).
    -- Les infos (nom, emplacement) ne sont demandées que pour les rares offres rentables.
    for jobKey, list in pairs(lotsByJob) do
        if onlyJobKey and jobKey ~= onlyJobKey then list = {} end     -- passage intermédiaire : la catégorie qui vient d'être lue
        for _, lot in ipairs(list) do
            if lot.quality and not QualityOn(lot.quality) then
                -- qualité décochée : ni calculée ni vérifiée
            elseif lot.price > 0 and NO_DISENCHANT[lot.itemKey.itemID] then
                stats.noDE = (stats.noDE or 0) + 1      -- impossible à désenchanter : jamais proposé
            elseif lot.price > 0 then
                local quality = lot.quality
                local ilvl = tonumber(lot.itemKey.itemLevel) or 0
                local name, link, equipLoc, baseIlvl
                local needInfo = (not quality) or ilvl <= 0
                if needInfo then
                    local q, bi
                    name, link, q, bi, _, _, _, _, equipLoc = GetItemInfo(lot.itemKey.itemID)
                    if q and bi then
                        quality = quality or q
                        if ilvl <= 0 then ilvl = bi end
                        baseIlvl = bi
                    else
                        RequestItemInfo(lot.itemKey.itemID)
                        missing = missing + 1
                        quality = nil
                    end
                end

                if quality and quality >= 2 and quality <= 4 and ilvl > 0 then
                    -- le résultat ne dépend que de (qualité, ilvl, arme) : calculé une fois, pas pour chacun des ~25 000 lots
                    local ck = quality * 100000 + ilvl * 2 + (lot.isWeapon and 1 or 0)
                    local c = calcCache[ck]
                    if c == nil then
                        local o, f = Outcomes(quality, ilvl, lot.isWeapon)
                        if o then
                            local ev, fl = Summarize(o)
                            c = { o, ev, fl, f }
                        else
                            c = false
                        end
                        calcCache[ck] = c
                    end
                    local outcomes, evNet, floorNet, fragile
                    if c then outcomes, evNet, floorNet, fragile = c[1], c[2], c[3], c[4] end
                    -- tri rapide sans créer de table : la très grande majorité des lots coûte plus que la marge ne le
                    -- permet ou rapporte moins que le gain minimum (seul le diagnostic des « presque rentables » est gardé)
                    if outcomes and (lot.price >= evNet * mult or evNet - lot.price < minProfit) then
                        local net = evNet - lot.price
                        if #nearMiss < 5 or net > nearMiss[#nearMiss].net then
                            table.insert(nearMiss, { itemID = lot.itemKey.itemID, quality = quality, ilvl = ilvl, price = lot.price,
                                net = net, risk = LossRisk(outcomes, lot.price),
                                why = (lot.price >= evNet * mult) and "marge" or "gain < minimum" })
                            table.sort(nearMiss, function(a, b) return a.net > b.net end)
                            if #nearMiss > 5 then table.remove(nearMiss) end
                        end
                        outcomes = nil
                    end
                    if outcomes then
                        local deal = {
                            key       = lot.key,
                            itemKey   = lot.itemKey,
                            quality   = quality,
                            ilvl      = ilvl,
                            outcomes  = outcomes,
                            evNet     = evNet,
                            floorNet  = floorNet,
                            maxBuyout = evNet * mult,      -- la marge s'applique toujours, même quand le résultat est certain
                            fragile  = fragile,
                            count     = 1,
                        }
                        -- AHPrice : si les désenchantements observés de CET objet valent moins que la table, ils
                        -- remplacent la table (règle de la valeur la plus basse) ; l'offre peut alors disparaître
                        local ok = ApplyPrice(deal, lot.price)
                        local events, mats = nil, nil
                        if ok then events, mats = AHP.Observed(lot.itemKey.itemID) end
                        if events then
                            local obs = AHP.Outcomes(events, mats)
                            local oEv, oFloor = Summarize(obs)
                            if oEv < evNet then
                                deal.outcomes, deal.evNet, deal.floorNet = obs, oEv, oFloor
                                deal.maxBuyout = oEv * mult
                                deal.observed = events
                                ok = ApplyPrice(deal, lot.price)
                                if ok then AHP.used[lot.itemKey.itemID] = true else AHP.rejected[lot.itemKey.itemID] = true end
                            else
                                deal.observedHigher = events
                            end
                        end
                        if ok then
                            -- offre rentable : on a besoin du nom et de l'emplacement (exclut chemises, tabards)
                            local realQuality = quality
                            if not link then
                                local q2, bi2
                                name, link, q2, bi2, _, _, _, _, equipLoc = GetItemInfo(lot.itemKey.itemID)
                                if not q2 then
                                    RequestItemInfo(lot.itemKey.itemID)
                                    missing = missing + 1
                                    link = nil
                                else
                                    baseIlvl = bi2
                                    realQuality = q2
                                end
                            end
                            if link and realQuality ~= quality then
                                -- la qualité réelle diffère de celle supposée par la catégorie : on n'affiche rien (sécurité)
                                stats.qualityMismatch = stats.qualityMismatch + 1
                            elseif link then
                                if baseIlvl then
                                    stats.ilvlChecked = stats.ilvlChecked + 1
                                    if baseIlvl ~= ilvl then stats.ilvlMismatch = stats.ilvlMismatch + 1 end
                                end
                                local cosmetic = C_Item and C_Item.IsCosmeticItem and C_Item.IsCosmeticItem(lot.itemKey.itemID)
                                -- arme ou armure, comme la catégorie lue (un résultat venu d'une autre recherche est écarté)
                                local classID = GetItemInfoInstant and select(6, GetItemInfoInstant(lot.itemKey.itemID))
                                local classOk = not classID or classID == (lot.isWeapon and 2 or 4)
                                if not classOk then stats.classMismatch = (stats.classMismatch or 0) + 1 end
                                if classOk and equipLoc and equipLoc ~= "" and not EXCLUDED_EQUIP[equipLoc] and not cosmetic then
                                    deal.link = link
                                    table.insert(deals, deal)
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    table.sort(deals, CompareDeals)
    return deals, missing
end

-- ---------------------------------------------------------------------------
-- Affichage
-- ---------------------------------------------------------------------------
local function RiskColor(risk)
    if risk <= 0.0005 then return "ff40ff40" end
    if risk <= 0.20 then return "ffd0ff40" end
    if risk <= 0.40 then return "ffffa020" end
    return "ffff4040"
end

local function FormatRisk(risk)
    local pct = risk * 100
    local text
    if pct <= 0.05 then
        text = "0%"
    elseif pct < 1 then
        text = "<1%"
    else
        text = string.format("%d%%", math.floor(pct + 0.5))
    end
    return "|c" .. RiskColor(risk) .. text .. "|r"
end

local function ShowDealTooltip(self)
    local deal = self.deal
    if not deal then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetHyperlink(deal.link)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Niveau d'objet utilisé :", tostring(deal.ilvl or "?"), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Achat immédiat :", FormatMoney(deal.buyout), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Annonces sous le seuil :", tostring(deal.count or 1), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Seuil d'achat (marge " .. MARGIN_PCT .. "%) :",
        FormatMoney(deal.maxBuyout), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Valeur de revente nette (EV) :", FormatMoney(deal.evNet), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Pire cas net :", FormatMoney(deal.floorNet), 1, 0.8, 0.2, 1, 0.8, 0.2)
    GameTooltip:AddDoubleLine("Risque de revente à perte :", FormatRisk(deal.risk or 0), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Valeur calculée sur :", deal.observed and string.format("%d désenchantements réels (AHPrice)", deal.observed)
        or (deal.observedHigher and string.format("table SDE (pas plus haute que %d réels)", deal.observedHigher)) or "table SDE", 1, 1, 1, 0.6, 0.8, 1)
    local bonus = {}
    for _, o in ipairs(deal.outcomes or {}) do
        if o.bonus and o.raw then bonus[o.id] = (bonus[o.id] or 0) + o.p end
    end
    for id, p in pairs(bonus) do
        GameTooltip:AddLine(string.format("Bonus possible non compté : %s (%s %% de chance)",
            tostring((GetItemInfo and GetItemInfo(id)) or id), (p < 0.01) and string.format("%.1f", p * 100) or string.format("%d", math.floor(p * 100 + 0.5))),
            0.6, 0.8, 1, true)
    end
    if deal.fragile then
        GameTooltip:AddLine("~ Composant proposé en très petite quantité : son prix est réduit de 40 % dans le calcul.", 1, 0.55, 0, true)
    end
    GameTooltip:Show()
end

local shownCount = 0

-- Regroupe les annonces quasi identiques (même objet, même niveau, prix à 5 % près) sur une seule ligne « xN »
local function GroupVerified()
    local groups, byKey = {}, {}
    for _, deal in ipairs(verified) do
      if QualityOn(deal.quality) then
        local gk = tostring(deal.itemKey and deal.itemKey.itemID) .. ":" .. tostring(deal.ilvl)
        local g = byKey[gk]
        if g and deal.buyout <= g.deal.buyout * 1.05 then
            g.n = g.n + (deal.count or 1)
        else
            g = { deal = deal, n = deal.count or 1 }
            groups[#groups + 1] = g
            byKey[gk] = g
        end
      end
    end
    return groups
end

-- Tri par colonne (clic sur un titre : croissant, puis décroissant au clic suivant). Sans choix : ordre d'arrivée,
-- qui suit le gain pondéré par le risque.
local SORT_VALUE = {
    name  = function(d) return ((d.link and d.link:match("%[(.-)%]")) or ""):lower() end,
    buy   = function(d) return d.buyout or 0 end,
    net   = function(d) return d.net or 0 end,
    pct   = function(d) return (d.buyout and d.buyout > 0) and (d.net or 0) / d.buyout or 0 end,
    worst = function(d) return (d.floorNet or 0) - (d.buyout or 0) end,
    risk  = function(d) return d.risk or 0 end,
}
local sortKey, sortDir = nil, 1

local function SortGroups(groups)
    local fn = sortKey and SORT_VALUE[sortKey]
    if not fn then return end
    table.sort(groups, function(a, b)
        local va, vb = fn(a.deal), fn(b.deal)
        if va ~= vb then
            if sortDir > 0 then return va < vb end
            return va > vb
        end
        local sa, sb = a.deal.score or 0, b.deal.score or 0
        if sa ~= sb then return sa > sb end
        return tostring(a.deal.key) < tostring(b.deal.key)
    end)
end

local function RebuildRows()
    local groups = GroupVerified()
    SortGroups(groups)
    shownCount = #groups
    for i = 1, MAX_DISPLAY_ITEMS do
        local row, g = rows[i], groups[i]
        if row then
            local deal = g and g.deal
            row.deal = deal
            if deal then
                if row.sel then if deal == selectedDeal then row.sel:Show() else row.sel:Hide() end end
                local pct = deal.buyout > 0 and math.floor(deal.net / deal.buyout * 100 + 0.5) or 0
                local count = g.n > 1 and string.format(" |cffffd100×%d|r", g.n) or ""
                local warn = deal.fragile and "|cffff8800~|r " or ""
                row.name:SetText(string.format("%s%s |cff9d9d9d%d|r%s", warn, deal.link or "?", deal.ilvl or 0, count))
                if row.icon then
                    local id = deal.itemKey and deal.itemKey.itemID
                    local tex = id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)))
                    row.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
                end
                local coins = Skin.Coins
                local signed = Skin.Signed
                row.buy:SetText(coins(deal.buyout))
                row.net:SetText(signed(deal.net))
                row.pct:SetText(string.format("|cff40ff40%d%%|r", pct))
                row.worst:SetText(signed(deal.floorNet - deal.buyout))
                row.risk:SetText(FormatRisk(deal.risk or 0))
                row:Show()
            else
                row:Hide()
            end
        end
    end
    if content then content:SetHeight(math.max(1, math.min(shownCount, MAX_DISPLAY_ITEMS) * ROW_HEIGHT)) end
end

local function RefreshView()
    RebuildRows()
    local extra = ""
    local alerts = CountKeys(matAlert)
    if alerts > 0 then
        extra = string.format(" | |cffff8800%d prix de composants hors norme|r", alerts)
    elseif HistoryDepth() < MAT_HIST_MIN then
        extra = string.format(" | prix de référence : %d/%d visites", HistoryDepth(), MAT_HIST_MIN)
    end
    SetStatus(string.format("|cffffd100%d offre(s)|r · %s lots lus · composants %d/%d · marge %d %%%s",
        shownCount, Skin.Number(CountLots()), CountKeys(matPrices), #MAT_IDS, MARGIN_PCT, (extra:gsub(" | ", " · "))))
end


-- ---------------------------------------------------------------------------
-- Vérification : on relit les vraies annonces des meilleurs candidats et on ne garde que celles avec un
-- prix d'achat immédiat sous le seuil. La liste est affichée au fur et à mesure SANS jamais être retriée :
-- une fois une ligne affichée, elle ne bouge plus.
-- ---------------------------------------------------------------------------
local function StopScan()
    scanning = false
    pending = nil
    queue = {}
    throttledSince = nil
    verifyToken = verifyToken + 1
end

local function FinishVerification()
    scanning = false
    progress.phase = "done"
    stats.seconds = GetTime() - (stats.startedAt or GetTime())
    RefreshView()
    if buyCtl.OnScanDone then buyCtl.OnScanDone() end
end

-- Met à jour une offre avec l'annonce réellement vérifiée ; false si elle n'est plus rentable
local function ApplyAuction(deal, auction)
    deal.auction = auction
    deal.count = auction.count or 1
    return ApplyPrice(deal, auction.buyout)
end

local function VerifyNext(token, idx, onDone)
    if token ~= verifyToken then return end
    local total = #candidates
    if #verified >= MAX_DISPLAY_ITEMS or idx > total or (stats.verifiedCount or 0) >= VERIFY_MAX then return onDone() end

    local deal = candidates[idx]
    stats.checked[deal.key] = true
    stats.verifiedCount = (stats.verifiedCount or 0) + 1
    if progress.phase == "verify" then progress.idx, progress.total = idx, total end
    SetStatus(string.format("Vérification des offres %d/%d... (%d confirmée(s))", idx, total, #verified))

    SendWhenReady(function()
        if token ~= verifyToken then return end
        queryDeal = deal
        Expect("item", deal.key, function(auction)
            if token ~= verifyToken then return end
            if auction and ApplyAuction(deal, auction) then
                table.insert(verified, deal)
                RebuildRows()
            end
            VerifyNext(token, idx + 1, onDone)
        end, ITEM_TIMEOUT)
        C_AuctionHouse.SendSearchQuery(deal.itemKey, SORTS, false)
    end)
end

-- Vérifie les candidats pas encore vérifiés (stats.checked), puis appelle onDone. waitMax : temps laissé aux infos
-- d'objets pour se charger (0 entre deux catégories : les objets sans infos seront repris au passage suivant).
local function RunVerification(token, waited, lastMissing, stalls, onDone, waitMax, onlyJobKey)
    if token ~= verifyToken then return end
    if waitMax > 0 then progress.phase = "info" end
    local list, missing = BuildCandidates(onlyJobKey)
    stats.noInfo = missing
    -- on laisse un instant aux infos d'objets pour se charger, tant que ça progresse
    stalls = (missing == lastMissing) and ((stalls or 0) + 1) or 0
    if missing > 0 and waited < waitMax and stalls < 3 then
        SetStatus(string.format("Chargement des informations d'objets... (%d restants)", missing))
        After(0.5, function() RunVerification(token, waited + 0.5, missing, stalls, onDone, waitMax, onlyJobKey) end)
        return
    end
    local fresh = {}
    for _, d in ipairs(list) do
        if not stats.checked[d.key] then fresh[#fresh + 1] = d end
    end
    candidates = fresh
    if waitMax > 0 then progress.phase = "verify" end
    RebuildRows()
    VerifyNext(token, 1, onDone)
end

-- Vérification complète des lots déjà lus (gain minimum modifié, fin de scan)
local function StartVerification()
    verifyToken = verifyToken + 1
    scanning = true
    verified, stats.checked, stats.verifiedCount = {}, {}, 0
    RunVerification(verifyToken, 0, nil, 0, FinishVerification, INFO_WAIT_MAX)
end

-- Recalcule les offres (marge ou gain minimum modifiés) sans refaire le scan
local function Revalidate()
    if ahOpen and not scanning and CountLots() > 0 then
        progress.startedAt = GetTime()
        selectedDeal, selectedAuction = nil, nil
        buyBtn:Disable()
        selectedText:SetText("Clic : vérifier puis acheter · double-clic : achat immédiat sans confirmation")
        StartVerification()
    else
        RefreshView()
    end
end

-- ---------------------------------------------------------------------------
-- Sélection et achat
-- ---------------------------------------------------------------------------
local function RemoveVerified(deal)
    for i = #verified, 1, -1 do
        if verified[i] == deal then table.remove(verified, i) end
    end
end

-- Relit les annonces de l'objet (données fraîches) avant d'autoriser l'achat
local function SelectDeal(deal)
    buyCtl.lastClick = GetTime()                  -- mode Auto : pas de nouveau scan pendant que vous choisissez
    if scanning then
        -- pendant le scan, l'HDV est occupé : pas de nouvelle recherche, mais l'annonce vérifiée peut être achetée
        selectedDeal, selectedAuction = deal, nil
        buyCtl.holdUntil = GetTime() + buyCtl.HOLD   -- le scan se met en pause : l'HDV sera libre pour l'achat
        buyBtn:Disable()
        selectedText:SetText("Scan en pause : double-cliquez sur la ligne pour l'acheter.")
        RebuildRows()
        return
    end
    selectedDeal, selectedAuction = deal, nil
    buyBtn:Disable()
    selectedText:SetText("Vérification de l'annonce...")
    RebuildRows()

    -- relecture après 0,3 s : un double-clic achète avant, sur un HDV libre (une lecture en cours fait ignorer l'achat)
    After(0.3, function()
    if selectedDeal ~= deal or purchase then return end
    SendWhenReady(function()
        if selectedDeal ~= deal then return end
        queryDeal = deal
        Expect("item", deal.key, function(auction)
            if selectedDeal ~= deal then return end
            if auction and ApplyAuction(deal, auction) then
                selectedAuction = auction
                local again = lastBought and lastBought.key == deal.key and lastBought.price == auction.buyout
                selectedText:SetText((again and "Encore une au même prix" or "Annonce vérifiée") .. ExposureText(deal, auction.buyout))
                buyBtn:SetText(again and "Racheter" or "Acheter")
                RebuildRows()
                buyBtn:Enable()
            else
                selectedText:SetText("Plus d'offre rentable pour cet objet : retiré de la liste.")
                RemoveVerified(deal)
                selectedDeal = nil
                RefreshView()
            end
        end, ITEM_TIMEOUT)
        C_AuctionHouse.SendSearchQuery(deal.itemKey, SORTS, false)
    end)
    end)
end

-- ---------------------------------------------------------------------------
-- Journal des résultats réels : achats confirmés, puis valeur obtenue au désenchantement (/sde bilan).
-- Information seulement : rien ici ne modifie les offres affichées.
-- ---------------------------------------------------------------------------
local DISENCHANT_SPELL = 13262
local deTrack = { pending = nil, lock = nil }   -- désenchantement en cours / dernier objet verrouillé dans les sacs

local function ItemNameFromLink(link)
    return link and link:match("%[(.-)%]") or nil
end

local function RecordPurchase(deal, price)
    if not deal or not price then return end
    SDEDB.ledger = SDEDB.ledger or {}
    local list = SDEDB.ledger
    -- composants possibles avec leurs quantités min et max : sert à rattacher un désenchantement à cet achat
    local mats = {}
    for _, o in ipairs(deal.outcomes or {}) do
        if o.id then
            local lo, hi = o.qMin or o.q or 1, o.qMax or o.q or 1
            local r = mats[o.id] or { lo, hi }
            r[1], r[2] = math.min(r[1], lo), math.max(r[2], hi)
            mats[o.id] = r
        end
    end
    if deal.quality == 3 then
        local row = FindRow(RARE_TABLE, deal.ilvl or 0)
        if row and row[4] and (row[5] or 0) > 0 then mats[row[4]] = { 1, 1 } end   -- bonus Nexus possible
    end
    list[#list + 1] = { t = Now(), itemID = deal.itemKey and deal.itemKey.itemID, name = ItemNameFromLink(deal.link) or "?",
        ilvl = deal.ilvl, quality = deal.quality, price = price, ev = deal.evNet, mats = mats }
    while #list > LEDGER_MAX do table.remove(list, 1) end
end

-- Dernier prix connu d'un composant (scan en cours, sinon dernière visite enregistrée)
local function LastKnownMatPrice(id)
    local p = matPrices[id]
    if p and p > 0 then return p end
    local list = type(SDEDB.matHist) == "table" and SDEDB.matHist[id]
    if type(list) == "table" and #list > 0 then return list[#list] end
    return 0
end

-- Les composants reçus sont-ils possibles pour cet achat ? (table de désenchantement de l'objet : composants et
-- quantités). Un résultat impossible veut dire que le désenchantement concernait un autre objet : jamais rattaché.
-- Hors rattachement par les seuls composants (strict), on tolère les composants des tranches voisines (±5 niveaux)
-- de la même qualité, au cas où une limite de tranche diffère sur Forever : une ceinture bleue qui « donne » des
-- essences d'objet vert reste refusée.
local function NeighbourMats(quality, ilvl)
    local ids, tbl, cols = {}, nil, nil
    if quality == 2 then tbl, cols = UNCOMMON_TABLE, { 3, 6, 9, 12 }
    elseif quality == 3 then tbl, cols = RARE_TABLE, { 3, 4 }
    elseif quality == 4 then tbl, cols = EPIC_TABLE, { 3 } end
    if not (tbl and ilvl) then return ids end
    for _, row in ipairs(tbl) do
        if ilvl >= row[1] - 5 and ilvl <= row[2] + 5 then
            for _, c in ipairs(cols) do if type(row[c]) == "number" then ids[row[c]] = true end end
        end
    end
    return ids
end

local function ResultFits(e, got, strict)
    if type(e.mats) ~= "table" or next(e.mats) == nil then return true end   -- anciens achats sans table : pas de contrôle
    local near = (not strict and e.quality) and NeighbourMats(e.quality, e.ilvl) or nil
    for id, q in pairs(got) do
        local r = e.mats[id]
        local inRange = r and (type(r) ~= "table" or (q >= r[1] and q <= r[2]))
        if not inRange and not (near and near[id] and q <= 6) then return false end
    end
    return true
end

-- Objet ciblé par le désenchantement : le jeu le verrouille dans le sac pendant le sort (ITEM_LOCK_CHANGED).
local function OnItemLock(bag, slot)
    if not slot or not (C_Container and C_Container.GetContainerItemLink) then return end
    local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
    if not (info and info.isLocked) then return end
    local link = C_Container.GetContainerItemLink(bag, slot)
    if not link then return end
    deTrack.lock = { link = link, t = GetTime() }
    local de = deTrack.pending
    if de and not de.link and GetTime() - de.gt < 3 then
        de.link = link
        Log("désenchantement : objet verrouillé " .. link)
    end
end

-- Début du désenchantement (UNIT_SPELLCAST_SENT, cible = nom de l'objet si le client le donne) ou, à défaut,
-- sa réussite (UNIT_SPELLCAST_SUCCEEDED)
local function OnDisenchantCast(target, source)
    if deTrack.pending and GetTime() - deTrack.pending.gt < 5 then return end   -- déjà pris en compte par SENT
    -- verrou tout récent seulement (posé au moment où l'objet est ciblé), et utilisé une seule fois : un verrou
    -- resté du désenchantement précédent faisait attribuer le butin d'un objet à un autre (enchaînements rapides)
    local lock = deTrack.lock
    local link = lock and (GetTime() - lock.t) < 1.5 and lock.link or nil
    deTrack.lock = nil
    deTrack.pending = { name = tostring(target or ""), t = Now(), gt = GetTime(), link = link }
    Log(string.format("désenchantement lancé (%s) : cible « %s », objet verrouillé %s", source or "?", tostring(target or ""), tostring(link)))
end

local function OnLootOpened()
    local de = deTrack.pending
    if not de then return end
    if Now() - de.t > 15 then
        deTrack.pending = nil
        Log("désenchantement : butin arrivé trop tard, ignoré")
        return
    end
    if not (GetNumLootItems and GetLootSlotLink) then return end
    local got, real, n = {}, 0, GetNumLootItems()
    for i = 1, n do
        local link = GetLootSlotLink(i)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id and MAT_SET[id] then
            local qty = 1
            if GetLootSlotInfo then
                local _, _, q = GetLootSlotInfo(i)
                qty = tonumber(q) or 1
            end
            got[id] = (got[id] or 0) + qty
            real = real + qty * LastKnownMatPrice(id) * AH_CUT
        end
    end
    if next(got) == nil then
        Log(string.format("désenchantement : butin sans composant (%d emplacement(s)), en attente", n))
        return                                        -- LOOT_READY peut précéder le remplissage : on attend LOOT_OPENED
    end
    deTrack.pending = nil

    -- Rattachement à un achat SDE pas encore désenchanté : 1) même objet (verrouillé dans le sac),
    -- 2) même nom (cible du sort), 3) le plus récent dont les composants possibles couvrent ceux reçus
    local list = SDEDB.ledger or {}
    local itemID = de.link and tonumber(de.link:match("item:(%d+)"))
    local name = (de.link and de.link:match("%[(.-)%]")) or (de.name ~= "" and de.name) or nil
    local entry, how
    for i = #list, 1, -1 do
        local e = list[i]
        if not e.got and itemID and e.itemID == itemID and ResultFits(e, got) then entry, how = e, "objet"; break end
    end
    if not entry and name then
        for i = #list, 1, -1 do
            local e = list[i]
            if not e.got and e.name == name and ResultFits(e, got) then entry, how = e, "nom"; break end
        end
    end
    if not entry and not itemID and not name then
        -- dernier recours : un achat dont la table de désenchantement permet exactement ce qui a été reçu
        -- (composants ET quantités). Plusieurs achats possibles : le plus récent, marqué « incertain ».
        local fits = 0
        for i = #list, 1, -1 do
            local e = list[i]
            if not e.got and type(e.mats) == "table" and next(e.mats) ~= nil then
                if ResultFits(e, got, true) then
                    fits = fits + 1
                    if not entry then entry = e end
                end
            end
        end
        if entry then how = fits > 1 and "composants, incertain" or "composants" end
    end
    if not entry then
        local why = ""
        if itemID or name then
            for i = #list, 1, -1 do
                local e = list[i]
                if not e.got and ((itemID and e.itemID == itemID) or (name and e.name == name)) then
                    why = " (composants reçus impossibles pour cet objet : butin d'un autre désenchantement)"
                    break
                end
            end
        end
        Log("désenchantement non rattaché à un achat SDE : " .. tostring(name or itemID or "objet inconnu") .. why)
        return
    end
    Log("désenchantement rattaché (" .. how .. ") : " .. tostring(entry.name))
    entry.got = got
    entry.how = how
    if real > 0 then
        entry.real = real
        print(string.format("|cff00ff00SDE|r : %s désenchanté : valeur obtenue %s (attendu %s, payé %s)",
            entry.name, FormatMoney(real), FormatMoney(entry.ev or 0), FormatMoney(entry.price or 0)))
    else
        print("|cff00ff00SDE|r : " .. entry.name .. " désenchanté : prix des composants inconnus, ouvrez l'HDV pour les relire.")
    end
end

-- Bilan des achats SDE (texte brut, affiché dans la fenêtre copiable) ; "reset" efface le journal
local function BuildBilanText(arg)
    if arg == "reset" then
        SDEDB.ledger = {}
        return "Journal des achats effacé."
    end
    local function money(c) return (FormatMoney(math.abs(c or 0)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    local function when(t) return (date and t and t > 0) and date("%d/%m %H:%M", t) or "?" end
    local list = SDEDB.ledger or {}
    local lines = { "=== SDE bilan ===" }
    if #list == 0 then
        lines[#lines + 1] = "Aucun achat enregistré."
        return table.concat(lines, "\n")
    end
    local spent, ev = 0, 0
    local nd, spentD, evD, realD = 0, 0, 0, 0
    for _, e in ipairs(list) do
        spent = spent + (e.price or 0)
        ev = ev + (e.ev or 0)
        if e.real and e.real > 0 then
            nd = nd + 1
            spentD, evD, realD = spentD + (e.price or 0), evD + (e.ev or 0), realD + e.real
        end
    end
    lines[#lines + 1] = string.format("%d achat(s) | payé %s | valeur attendue %s", #list, money(spent), money(ev))
    if nd > 0 then
        local gap = evD > 0 and (realD / evD - 1) * 100 or 0
        local gain = realD - spentD
        lines[#lines + 1] = string.format("%d désenchanté(s) | payé %s | attendu %s | obtenu %s (%+.0f %% par rapport à l'attendu) | gain %s%s",
            nd, money(spentD), money(evD), money(realD), gap, gain < 0 and "-" or "+", money(gain))
    else
        lines[#lines + 1] = "Aucun désenchantement relevé pour l'instant."
    end
    lines[#lines + 1] = "Valeur obtenue = composants reçus aux derniers prix connus, après 5 % de frais. Revente non suivie."
    lines[#lines + 1] = ""
    lines[#lines + 1] = "--- détail, du plus récent au plus ancien ---"
    for i = #list, 1, -1 do
        local e = list[i]
        local result
        if e.real and e.real > 0 then
            local parts = {}
            for id, q in pairs(e.got or {}) do parts[#parts + 1] = q .. "x " .. tostring((GetItemInfo and GetItemInfo(id)) or id) end
            result = "obtenu " .. money(e.real) .. " (" .. table.concat(parts, ", ") .. ")" .. (e.how and (" [rattaché par " .. e.how .. "]") or "")
        elseif e.got then
            result = "désenchanté, prix des composants inconnus"
        else
            result = "pas encore désenchanté"
        end
        lines[#lines + 1] = string.format("%s | %s (ilvl %s) | payé %s | attendu %s | %s", when(e.t), tostring(e.name), tostring(e.ilvl or "?"),
            money(e.price), money(e.ev), result)
    end
    return table.concat(lines, "\n")
end

-- L'HDV confirme (ou non) l'achat : on relit l'objet, qui reste affiché s'il existe une autre annonce rentable
local function FinishPurchase(p, message)
    if purchase ~= p then return end
    purchase = nil
    if message then SetStatus(message) end
    if p.refused or p.timedOut then
        -- annonce déjà vendue (ou or insuffisant, ou pas de réponse) : la ligne est retirée sans nouvelle requête,
        -- pour ne pas bloquer l'HDV. Si l'achat a quand même eu lieu, l'annonce n'existe plus de toute façon.
        RemoveVerified(p.deal)
        selectedDeal, selectedAuction = nil, nil
        selectedText:SetText((p.refused and "Annonce déjà vendue (ou or insuffisant)" or "Pas de réponse de l'HDV")
            .. " : ligne retirée. « Revérifier » relit les autres offres.")
        RefreshView()
        return
    end
    if scanning then
        if p.bought then RemoveVerified(p.deal) end
        selectedDeal, selectedAuction = nil, nil
        selectedText:SetText((message or "") .. " Les annonces suivantes seront relues après le scan (clic sur la ligne).")
        RebuildRows()
        return
    end
    SelectDeal(p.deal)
end

-- « Revérifier » : relit uniquement les offres affichées (une recherche par objet, ≈ 0,6 s chacune) et retire celles
-- qui ont été vendues ou ne sont plus rentables. Pas de scan complet de l'HDV.
local function RecheckShown()
    if not ahOpen or scanning or purchase then return end
    local list = {}
    for _, d in ipairs(verified) do list[#list + 1] = d end
    if #list == 0 then return end
    verifyToken = verifyToken + 1
    local token = verifyToken
    scanning = true
    progress.startedAt = GetTime()
    progress.phase, progress.idx, progress.total = "verify", 1, #list
    selectedDeal, selectedAuction = nil, nil
    buyBtn:Disable()
    local removed = 0
    local function step(i)
        if token ~= verifyToken then return end
        if i > #list then
            scanning = false
            progress.phase = "done"
            RefreshView()
            selectedText:SetText(string.format("Revérification terminée : %d offre(s) retirée(s) (vendues ou plus rentables).", removed))
            return
        end
        local deal = list[i]
        progress.idx = i
        SetStatus(string.format("Revérification %d/%d...", i, #list))
        SendWhenReady(function()
            if token ~= verifyToken then return end
            queryDeal = deal
            Expect("item", deal.key, function(auction)
                if token ~= verifyToken then return end
                if not (auction and ApplyAuction(deal, auction)) then
                    RemoveVerified(deal)
                    removed = removed + 1
                end
                RebuildRows()
                step(i + 1)
            end, ITEM_TIMEOUT)
            C_AuctionHouse.SendSearchQuery(deal.itemKey, SORTS, false)
        end)
    end
    step(1)
end

-- Achat avec confirmation (prix d'achat immédiat uniquement, jamais d'enchère)
local DoBuy
StaticPopupDialogs["SDE_CONFIRM_BUY"] = {
    text = "Acheter %s pour %s ?",
    button1 = ACCEPT,
    button2 = CANCEL,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    -- achète exactement l'annonce affichée dans la confirmation (data), même si la sélection a changé depuis
    OnAccept = function(_, data) DoBuy(data) end,
}

-- Envoie l'achat de l'annonce sélectionnée (déjà revérifiée et recalculée par SelectDeal), ou de celle que la
-- fenêtre de confirmation a affichée (target = { deal, auction }).
DoBuy = function(target)
    local deal = target and target.deal or selectedDeal
    local auction = target and target.auction or selectedAuction
    if not ahOpen or not deal or not auction or purchase then return end
    if GetMoney and tonumber(GetMoney()) and tonumber(GetMoney()) < auction.buyout then
        SetStatus("Or insuffisant pour cet achat.")
        return
    end
    -- Un achat envoyé pendant qu'une lecture est en cours est ignoré par l'HDV (constaté sur Forever) : on ne l'envoie
    -- pas, on met les lectures en pause et on prévient dès que l'HDV est libre (l'achat exige un clic du joueur).
    local ready = not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
    local since = GetTime() - buyCtl.lastSend
    if (pending or not ready) and since < buyCtl.BUSY then
        buyCtl.holdUntil = GetTime() + buyCtl.HOLD
        Log(string.format("achat retenu : HDV occupé (lecture envoyée il y a %.2f s, throttle %s)", since, tostring(ready)))
        SetStatus("HDV occupé une fraction de seconde : recliquez dans un instant.")
        selectedText:SetText("HDV occupé : lectures en pause, recliquez dès « Prêt ».")
        buyCtl.waitReady = buyCtl.waitReady + 1
        local w = buyCtl.waitReady
        local function poll(n)
            if w ~= buyCtl.waitReady or purchase or n > 30 then return end
            local ok = not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
            if ok and not pending then
                buyCtl.holdUntil = math.max(buyCtl.holdUntil, GetTime() + buyCtl.HOLD)
                SetStatus("Prêt : recliquez pour acheter.")
                selectedText:SetText("Prêt : recliquez pour acheter.")
                return
            end
            After(0.1, function() poll(n + 1) end)
        end
        After(0.1, function() poll(1) end)
        return
    end
    local p = { deal = deal, price = auction.buyout }
    purchase = p
    buyCtl.waitReady = buyCtl.waitReady + 1
    buyCtl.lastBuyAt = GetTime()
    selectedAuction = nil
    buyBtn:Disable()
    SetStatus("Achat envoyé à l'HDV...")
    Log(string.format("achat envoyé (throttle %s, dernière lecture il y a %.2f s)", tostring(ready), since))
    C_AuctionHouse.PlaceBid(auction.auctionID, auction.buyout)
    After(PURCHASE_TIMEOUT, function()
        if purchase ~= p then return end
        p.timedOut = true
        buyCtl.late = { p = p, t = GetTime() }
        Log("achat sans réponse de l'HDV après " .. PURCHASE_TIMEOUT .. " s")
        FinishPurchase(p, "Pas de réponse de l'HDV.")
    end)
end

-- Achat : confirmation la première fois ; rachat direct tant que l'annonce suivante du même objet a exactement le
-- même prix que celle qui vient d'être achetée (la rentabilité a été recalculée par SelectDeal). Prix différent =
-- nouvelle confirmation avec le nouveau prix.
local function BuySelected()
    if not selectedAuction or not selectedDeal then return end
    if lastBought and lastBought.key == selectedDeal.key and lastBought.price == selectedAuction.buyout then
        DoBuy()
        return
    end
    local dialog = StaticPopup_Show("SDE_CONFIRM_BUY", selectedDeal.link or "l'objet", FormatMoney(selectedAuction.buyout))
    if dialog then dialog.data = { deal = selectedDeal, auction = selectedAuction } end
    if dialog and dialog.SetFrameStrata then
        dialog:SetFrameStrata("FULLSCREEN_DIALOG")   -- toujours devant la fenêtre SDE
        if dialog.Raise then dialog:Raise() end
    end
end

-- Double-clic sur une ligne : achat immédiat, sans confirmation, de l'annonce vérifiée (son prix est fixe :
-- si elle a été vendue entre-temps, l'HDV refuse l'achat et rien n'est dépensé).
local function QuickBuy(deal)
    if not deal or purchase or not deal.auction or not deal.auction.auctionID then return end
    selectedDeal, selectedAuction = deal, deal.auction
    RebuildRows()
    DoBuy()
end

-- ---------------------------------------------------------------------------
-- Scan : composants, puis armures et armes par qualité (arrêt au prix plafond), puis vérification
-- ---------------------------------------------------------------------------
local ScanJob

-- Secours (si la catégorie n'a pas tout donné) : un composant à la fois
local function ScanMatsItems(list, idx, onDone)
    if idx > #list then return onDone() end
    local matID = list[idx]
    SetStatus(string.format("Prix des composants %d/%d...", idx, #list))

    SendWhenReady(function()
        Expect("commodity", matID, function(price)
            if price and price.price > 0 then
                matPrices[matID] = price.price
                matQty[matID] = price.qty
            end
            ScanMatsItems(list, idx + 1, onDone)
        end, COMMODITY_TIMEOUT)
        C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(matID), SORTS, false)
    end)
end

-- Lit la catégorie « Enchantement » : prix le plus bas de chaque composant, en une ou deux requêtes
local function MatsBrowse(page, onDone)
    Expect("browse", MATS_JOB, function(entries)
        if entries then
            for _, e in ipairs(entries) do
                if MAT_SET[e.itemKey.itemID] and e.price > 0 then
                    matPrices[e.itemKey.itemID] = e.price
                    matQty[e.itemKey.itemID] = e.qty
                end
            end
        end

        if entries and page < MAT_BROWSE_PAGES and not C_AuctionHouse.HasFullBrowseResults() then
            SendWhenReady(function()
                MatsBrowse(page + 1, onDone)
                C_AuctionHouse.RequestMoreBrowseResults()
            end)
        else
            onDone()
        end
    end)
end

local function ScanMats(onDone)
    matPrices, matQty = {}, {}
    MATS_JOB.acc = nil
    matsSource = "catégorie"
    SetStatus("Prix des composants...")
    SendWhenReady(function()
        MatsBrowse(1, function()
            if CountKeys(matPrices) >= MIN_MATS_FROM_BROWSE then return onDone() end
            -- la catégorie n'a pas renvoyé l'essentiel : on complète composant par composant
            matsSource = "un par un (secours)"
            local missing = {}
            for _, id in ipairs(MAT_IDS) do
                if not matPrices[id] then missing[#missing + 1] = id end
            end
            ScanMatsItems(missing, 1, onDone)
        end)
        C_AuctionHouse.SendBrowseQuery({
            searchString = "",
            sorts = SORTS,
            filters = {},
            itemClassFilters = { { classID = MATS_JOB.classID, subClassID = MATS_JOB.subClassID } },
        })
    end)
end

-- Dédoublonnage des tranches de niveau : un même lot (objet, niveau, suffixe, prix) ne peut appartenir qu'à une
-- tranche. Si l'HDV renvoie dans une tranche des lots déjà lus (filtre ignoré, ou niveau ramené à une limite), ces
-- lots sont écartés : rien n'est jamais compté deux fois, quel que soit le comportement du serveur. Une tranche dont
-- la première page n'est que doublons est abandonnée ; trois de suite = filtre ignoré, recherche unique ensuite.
local bandSeen = {}
local function RowKey(e)
    local k = e.itemKey
    return k.itemID .. ":" .. tostring(k.itemLevel) .. ":" .. tostring(k.itemSuffix) .. ":" .. tostring(k.battlePetSpeciesID) .. ":" .. tostring(e.price)
end
local function DedupBand(job, entries)
    local seen = bandSeen[job.group]
    if not seen then seen = {}; bandSeen[job.group] = seen end
    local from = (job.deduped or 0) + 1
    local kept, dup = from - 1, 0
    for i = from, #entries do
        local e = entries[i]
        local key = RowKey(e)
        if seen[key] then
            dup = dup + 1
        else
            seen[key] = true
            kept = kept + 1
            entries[kept] = e
        end
    end
    for i = #entries, kept + 1, -1 do entries[i] = nil end
    job.deduped = kept
    return dup, (#entries - from + 1) + dup
end

local function WaitForBrowse(job, idx, page)
    Expect("browse", job, function(entries)
        local dupOnly = false
        if entries and job.band then
            local dup, total = DedupBand(job, entries)
            if dup > 0 then
                stats.dupRows = (stats.dupRows or 0) + dup
                if page == 1 and dup >= total * 0.9 then
                    dupOnly = true
                    stats.dupBands = (stats.dupBands or 0) + 1
                    job.dupStreak = 1
                    Log(string.format("tranche %s : %d lot(s) déjà lus dans une autre tranche, tranche abandonnée", job.key, dup))
                end
            end
        end
        if entries then lotsByJob[job.key] = entries end
        if dupOnly then
            local streak = (bandSeen[job.group].streak or 0) + 1
            bandSeen[job.group].streak = streak
            if streak == 3 then
                -- l'HDV renvoie toujours la même liste : la première tranche contenait déjà toute la catégorie
                SDEDB.bandsDisabled = true
                for _, other in ipairs(SCAN_JOBS) do
                    if other.group == job.group and not other.done then other.merged = true end
                end
                Log("filtre de niveau ignoré par l'HDV pour " .. job.group .. " (3 tranches en double) : recherche unique aux prochains scans")
            end
            job.done = true
            return ScanJob(idx + 1)
        elseif entries and job.band and page == 1 and #entries > 0 then
            bandSeen[job.group].streak = 0
        end
        if entries and #entries > 0 and page == 1 then
            job.sorted = IsSortedAscending(entries)
            if not job.sorted then stats.unsorted = stats.unsorted + 1 end
            Log(string.format("tri %s p1: %d lignes, trié par prix croissant: %s, limite %.0f",
                tostring(job.key), #entries, tostring(job.sorted), job.limit or -1))
        end

        local more = entries and page < MAX_BROWSE_PAGES and not C_AuctionHouse.HasFullBrowseResults()
        if entries and page >= MAX_BROWSE_PAGES and not C_AuctionHouse.HasFullBrowseResults() then
            stats.pagesCapped = stats.pagesCapped + 1
            Log("page maximale atteinte pour " .. tostring(job.key) .. " (" .. #entries .. " lignes) : lecture incomplète")
        end
        if more and #entries > 0 and job.sorted and entries[#entries].price > job.limit then
            stats.earlyStops = stats.earlyStops + 1      -- liste triée : tout le reste coûte trop cher pour être rentable
            more = false
        end

        if more then
            SendWhenReady(function()
                WaitForBrowse(job, idx, page + 1)
                C_AuctionHouse.RequestMoreBrowseResults()
            end)
        else
            job.done = true
            -- mémorise la taille de la catégorie pour estimer la progression du prochain scan
            if entries and #entries > 0 and C_AuctionHouse.HasFullBrowseResults() then
                SDEDB.jobLots = SDEDB.jobLots or {}
                SDEDB.jobLots[job.key] = #entries
            end
            -- les offres de cette catégorie sont vérifiées et affichées tout de suite, avant de lire la suivante
            verifyToken = verifyToken + 1
            local before = #verified
            RunVerification(verifyToken, 0, nil, 0, function()
                local gained = #verified - before
                if job.band and gained > 0 and type(SDEDB.bandHits) == "table" then
                    SDEDB.bandHits[job.key] = (SDEDB.bandHits[job.key] or 0) + gained
                end
                ScanJob(idx + 1)
            end, 0, job.key)
        end
    end)
end

function ScanJob(idx)
    local job = SCAN_JOBS[idx]
    if job and job.merged then return ScanJob(idx + 1) end     -- tranche abandonnée : sa catégorie est lue en entier
    if not job then
        for k in pairs(bandSeen) do bandSeen[k] = nil end      -- dédoublonnage terminé : ≈ 28 000 clés libérées
        -- dernier passage : objets dont les infos manquaient encore, avec un délai pour les charger
        verifyToken = verifyToken + 1
        return RunVerification(verifyToken, 0, nil, 0, FinishVerification, INFO_WAIT_MAX)
    end
    job.acc, job.sorted = nil, false

    -- prix d'achat maximal possible : au-delà, aucune offre de cette tâche ne peut être affichée
    local ceiling = JobCeiling(job)
    job.limit = math.min(ceiling * (1 - MARGIN_PCT / 100), ceiling - GetMinProfit())
    if not QualityOn(job.quality) then
        Log(job.label .. " ignorées : qualité décochée")
        job.skipped = true
        stats.skippedQuality = (stats.skippedQuality or 0) + 1
        return ScanJob(idx + 1)
    end
    if job.limit <= 0 then
        -- même gratuit, aucun objet de cette catégorie ne peut rapporter le gain minimum : inutile de la lire
        Log(string.format("%s ignorées : valeur max %.0f, inférieure au gain minimum %.0f", job.label, ceiling, GetMinProfit()))
        stats.skipped = (stats.skipped or 0) + 1
        job.skipped = true
        return ScanJob(idx + 1)
    end
    SetStatus("Scan des " .. job.label .. "...")

    SendWhenReady(function()
        WaitForBrowse(job, idx, 1)
        C_AuctionHouse.SendBrowseQuery({
            searchString = "",
            sorts = SORTS,
            filters = job.filters,
            itemClassFilters = { { classID = job.classID } },
            minLevel = job.minLevel,
            maxLevel = job.maxLevel,
        })
    end)
end

-- Scan complet : composants (toujours relus, ils déterminent toute la valeur), puis armures et armes
local function StartScan()
    if not ahOpen then
        SetStatus("Ouvrez l'hôtel des ventes pour scanner.")
        return
    end
    StopScan()
    AHP.Reset()
    lotsByJob, candidates, verified = {}, {}, {}
    selectedDeal, selectedAuction, purchase, lastBought = nil, nil, nil, nil
    buyBtn:Disable()
    buyBtn:SetText("Acheter")
    selectedText:SetText("Clic : vérifier puis acheter · double-clic : achat immédiat sans confirmation")
    stats.timeouts, stats.earlyStops, stats.unsorted, stats.noInfo, stats.pagesCapped = 0, 0, 0, 0, 0
    stats.browseAdded, stats.browseFull = 0, 0
    stats.skipped, stats.dupRows, stats.dupBands = 0, 0, 0
    stats.checked, stats.verifiedCount, stats.skippedQuality = {}, 0, 0
    scanMinProfit = GetMinProfit()
    stats.startedAt = GetTime()
    progress.startedAt = stats.startedAt
    progress.phase, progress.idx, progress.total = "mats", 0, 0
    BuildScanJobs(not SDEDB.bandsDisabled)
    for k in pairs(bandSeen) do bandSeen[k] = nil end
    if type(SDEDB.bandHits) ~= "table" then SDEDB.bandHits = {} end
    for k, v in pairs(SDEDB.bandHits) do                   -- mémoire des tranches rentables : s'efface peu à peu
        v = (tonumber(v) or 0) * 0.8
        SDEDB.bandHits[k] = (v >= 0.05) and v or nil
    end
    scanning = true
    RebuildRows()
    ScanMats(function()
        ComputeMatRefs()        -- d'abord la médiane des visites précédentes...
        RecordMatHistory()      -- ...puis seulement on y ajoute les prix de cette visite
        progress.phase = "browse"
        ScanJob(1)
    end)
end

-- Gain minimum (commande /sde profit ou réglage de la fenêtre). Les lots lus sont réévalués sans rescan ;
-- seul un seuil abaissé alors que des catégories ont été sautées au dernier scan oblige à relire l'HDV.
local function RefreshProfitControl()
    if not profitFields.g then return end
    local v = math.floor(GetMinProfit() + 0.5)
    local parts = { g = math.floor(v / 10000), s = math.floor((v % 10000) / 100), c = v % 100 }
    for key, box in pairs(profitFields) do
        if not (box.HasFocus and box:HasFocus()) then box:SetText(tostring(parts[key])) end
    end
end

local function ApplyMinProfit(value)
    SDEDB.minProfit = value
    RefreshProfitControl()
    if ahOpen and (stats.skipped or 0) > 0 and value < (scanMinProfit or value) then
        StartScan()
    else
        Revalidate()
    end
end

-- Fenêtre de debug : EditBox multiligne, texte sélectionnable (Ctrl+A puis Ctrl+C)
local debugFrame, debugEdit

local function BuildDebugText()
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local build, toc = "?", "?"
    if GetBuildInfo then local _, b, _, t = GetBuildInfo(); build, toc = b, t end
    add("=== SDE debug v" .. tostring(C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?") .. " ===")
    add(string.format("client: build %s, interface %s", tostring(build), tostring(toc)))
    add("tri demandé: sortOrder=" .. tostring(SORTS[1].sortOrder) .. " reverse=" .. tostring(SORTS[1].reverseSort)
        .. " | Enum.Price=" .. tostring(Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price))
    add(string.format("composants %d/%d (%s) | lots %d | candidats %d | affichées %d",
        CountKeys(matPrices), #MAT_IDS, matsSource, CountLots(), #candidates, #verified))
    add(string.format("lecture des pages : %d par lignes ajoutées, %d par liste complète (1 par recherche attendu) | mémoire SDE %s",
        stats.browseAdded or 0, stats.browseFull or 0,
        (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) and (pcall(UpdateAddOnMemoryUsage) and string.format("%.1f Mo", (GetAddOnMemoryUsage("sde") or 0) / 1024) or "?") or "?"))
    add(string.format("expirations %d | arrêts précoces %d | catégories non triées %d | pages max atteintes %d | ilvl annonce ≠ base %d/%d | qualité ≠ catégorie %d | arme/armure ≠ catégorie %d | infos manquantes %d | lots non désenchantables écartés %d | durée %.0fs",
        stats.timeouts, stats.earlyStops, stats.unsorted, stats.pagesCapped, stats.ilvlMismatch, stats.ilvlChecked, stats.qualityMismatch, stats.classMismatch or 0, stats.noInfo, stats.noDE or 0, stats.seconds or 0))
    add(string.format("tranches de niveau : %s | lots en double écartés %d | tranches en double abandonnées %d",
        SDEDB.bandsDisabled and "désactivées (filtre ignoré par l'HDV)" or "actives", stats.dupRows or 0, stats.dupBands or 0))
    add(string.format("prix de référence AHPrice (True Value) : %s", AHP.PriceFn() and (CountKeys(AHP.refSource) .. " composant(s) sur 24 plus bas que l'historique SDE ou sans historique") or "indisponible (AHPrice absent)"))
    add(string.format("AHPrice : %s | objets évalués sur désenchantements réels %d, écartés par eux %d (min. %d désenchantements)",
        (type(AHPriceExpected) == "table" or type(AHPriceDB) == "table") and "chargé" or "absent", CountKeys(AHP.used), CountKeys(AHP.rejected), AHP.MIN_EVENTS))
    add(string.format("marge %d%% | issues rares <= %d%% plafonnées | gain net min %s | HDV ouvert %s | throttle prêt %s",
        MARGIN_PCT, Bonus.MAX_P * 100, (FormatMoney(GetMinProfit()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), tostring(ahOpen),
        tostring(C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and C_AuctionHouse.IsThrottledMessageSystemReady())))
    add("")
    add("--- prix des composants (cuivre) ---")
    for _, id in ipairs(MAT_IDS) do
        local price, fragile, capped = GetMatPrice(id)
        local hist = type(SDEDB.matHist) == "table" and SDEDB.matHist[id]
        add(string.format("%d = %s (brut %s, quantité %s, réf %s sur %d visite(s))%s%s", id, tostring(price), tostring(matPrices[id]), tostring(matQty[id]),
            matRef[id] and string.format("%.0f", matRef[id]) or "-", type(hist) == "table" and #hist or 0,
            fragile and " FRAGILE" or "", capped and " PLAFONNÉ" or ""))
    end
    add("")
    add("--- offres affichées ---")
    for i, d in ipairs(verified) do
        add(string.format("%d. %s%s | ilvl %s | achat %.0f | net %.0f | brut %.0f | risque %.0f%%", i, d.fragile and "~" or "",
            tostring(d.link or d.key), tostring(d.ilvl), d.buyout or 0, d.net or 0, d.gross or 0, (d.risk or 0) * 100))
    end
    add("")
    add("--- 5 lots refusés les plus proches d'être rentables (net moyen, raison du refus) ---")
    for i, m in ipairs(nearMiss) do
        local name = GetItemInfo and GetItemInfo(m.itemID)
        add(string.format("%d. %s | qualité %d | ilvl %d | achat %.0f | net %.0f | risque %.0f%% | %s", i, name or ("objet " .. m.itemID),
            m.quality or 0, m.ilvl or 0, m.price or 0, m.net or 0, (m.risk or 0) * 100, m.why))
    end
    add(string.format("catégories ignorées au dernier scan : %d", stats.skipped or 0))
    add("")
    add("--- journal ---")
    for _, l in ipairs(debugLog) do add(l) end
    return table.concat(lines, "\n")
end

local function ShowDebug(builder, title)
    if not debugFrame then
        debugFrame = CreateFrame("Frame", "SDEDebugFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        debugFrame:SetSize(620, 460)
        debugFrame:SetPoint("CENTER")
        debugFrame:SetFrameStrata("FULLSCREEN_DIALOG")
        debugFrame:SetToplevel(true)
        debugFrame:SetMovable(true)
        debugFrame:EnableMouse(true)
        debugFrame:RegisterForDrag("LeftButton")
        debugFrame:SetScript("OnDragStart", debugFrame.StartMoving)
        debugFrame:SetScript("OnDragStop", debugFrame.StopMovingOrSizing)
        if debugFrame.SetBackdrop then
            debugFrame:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 16,
                insets = { left = 4, right = 4, top = 4, bottom = 4 },
            })
        end

        -- deux onglets : Bilan (par défaut depuis le bouton de la minicarte) et Debug
        debugFrame.tabs = {}
        for i, def in ipairs({ { "Bilan", BuildBilanText, "SDE bilan" }, { "Debug", BuildDebugText, "SDE debug" } }) do
            local tab = CreateFrame("Button", "SDEDebugTab" .. i, debugFrame, "UIPanelButtonTemplate")
            tab:SetSize(70, 22)
            tab:SetPoint("TOPLEFT", 12 + (i - 1) * 74, -10)
            tab:SetText(def[1])
            tab.builder, tab.title = def[2], def[3]
            tab:SetScript("OnClick", function(self) ShowDebug(self.builder, self.title) end)
            debugFrame.tabs[i] = tab
        end
        debugFrame.titleText = debugFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        debugFrame.titleText:SetPoint("LEFT", debugFrame.tabs[2], "RIGHT", 10, 0)
        -- Échap ferme la fenêtre (liste des fenêtres fermées par Échap de l'interface)
        if UISpecialFrames then table.insert(UISpecialFrames, "SDEDebugFrame") end

        local close = CreateFrame("Button", nil, debugFrame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() debugFrame:Hide() end)

        local refresh = CreateFrame("Button", nil, debugFrame, "UIPanelButtonTemplate")
        refresh:SetSize(90, 22)
        refresh:SetPoint("TOPRIGHT", close, "TOPLEFT", -6, -2)
        refresh:SetText("Rafraîchir")

        local scroll = CreateFrame("ScrollFrame", "SDEDebugScroll", debugFrame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -40)
        scroll:SetPoint("BOTTOMRIGHT", -34, 14)

        debugEdit = CreateFrame("EditBox", "SDEDebugEdit", scroll)
        debugEdit:SetMultiLine(true)
        debugEdit:SetAutoFocus(false)
        debugEdit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        debugEdit:SetWidth(560)
        debugEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); debugFrame:Hide() end)
        -- empêche la modification : le texte reste celui du rapport
        debugEdit:SetScript("OnTextChanged", function(self, userInput)
            if userInput and self.reportText then
                self:SetText(self.reportText)
                self:HighlightText()
            end
        end)
        scroll:SetScrollChild(debugEdit)

        refresh:SetScript("OnClick", function()
            local ok, text = pcall(debugFrame.builder or BuildDebugText)
            debugEdit.reportText = ok and text or ("Erreur de génération du rapport : " .. tostring(text))
            debugEdit:SetText(debugEdit.reportText)
            debugEdit:SetFocus()
            debugEdit:HighlightText()
        end)
        debugFrame.refresh = refresh
    end
    debugFrame.builder = builder or BuildDebugText
    for _, tab in ipairs(debugFrame.tabs) do
        local active = tab.builder == debugFrame.builder
        if active then tab:LockHighlight() else tab:UnlockHighlight() end
    end
    debugFrame.titleText:SetText(((title and not title:find("^SDE bilan") and not title:find("^SDE debug")) and (title .. " - ") or "")
        .. "Ctrl+A puis Ctrl+C pour copier, Échap pour fermer")
    debugFrame:Show()
    debugFrame.refresh:Click()
end

-- ---------------------------------------------------------------------------
-- Fenêtre : collée à droite de la fenêtre de l'HDV, même hauteur
-- ---------------------------------------------------------------------------
ui = Skin.TryFrame("Frame", "SDEWindow", UIParent, "ButtonFrameTemplate")
Skin.framed = ui ~= nil and type(ui.Inset) == "table"
if not Skin.framed then
    if ui then ui:Hide(); ui:ClearAllPoints() end      -- modèle présent mais incomplet : cadre d'essai écarté
    ui = CreateFrame("Frame", "SDEWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if ui.SetBackdrop then
        ui:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
    end
end
ui:SetSize(WINDOW_WIDTH, 540)
ui:SetFrameStrata("HIGH")          -- au-dessus de l'HDV, mais SOUS les fenêtres de confirmation (strate DIALOG)
ui:SetToplevel(true)
ui:SetClampedToScreen(true)
ui:EnableMouse(true)
ui:Hide()

local function DockWindow()
    ui:ClearAllPoints()
    local ah = _G.AuctionHouseFrame
    if ah then
        ui:SetPoint("TOPLEFT", ah, "TOPRIGHT", 2, 0)
        ui:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT", 2, 0)
        ui:SetWidth(WINDOW_WIDTH)
    else
        ui:SetSize(WINDOW_WIDTH, 540)
        ui:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end
DockWindow()

-- Titre, portrait (icône de désenchantement), bouton de fermeture
do
    local TITLE = "Safe Disenchantment"
    local titled = false
    if Skin.framed then
        if ui.SetTitle then titled = pcall(ui.SetTitle, ui, TITLE) end
        if not titled and type(ui.TitleText) == "table" then ui.TitleText:SetText(TITLE); titled = true end
        local icon = "Interface\\Icons\\INV_Enchant_Disenchant"
        local portrait = false
        if ui.SetPortraitToAsset then portrait = pcall(ui.SetPortraitToAsset, ui, icon) end
        if not portrait and type(ui.portrait) == "table" and ui.portrait.SetTexture then
            portrait = pcall(ui.portrait.SetTexture, ui.portrait, icon)
        end
        Skin.left = portrait and 62 or 12
        if not portrait and ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, ui) end
        if type(ui.CloseButton) == "table" then ui.CloseButton:SetScript("OnClick", function() ui:Hide() end) end
    else
        Skin.left = 14
        local closeBtn = CreateFrame("Button", "SDECloseBtn", ui, "UIPanelCloseButton")
        closeBtn:SetSize(24, 24)
        closeBtn:SetPoint("TOPRIGHT", -6, -6)
        closeBtn:SetScript("OnClick", function() ui:Hide() end)
    end
    if not titled then
        local title = ui:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, Skin.framed and -5 or -12)
        title:SetText(TITLE)
    end
end

-- Zone de la liste : le fond encadré du modèle Blizzard, ou un fond sombre simple
do
    local area = Skin.framed and ui.Inset or CreateFrame("Frame", nil, ui)
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", ui, "TOPLEFT", Skin.framed and 4 or 12, -92)
    area:SetPoint("BOTTOMRIGHT", ui, "BOTTOMRIGHT", Skin.framed and -6 or -12, 52)
    if not Skin.framed then
        local bg = area:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(area)
        bg:SetColorTexture(0, 0, 0, 0.35)
    end
    Skin.list = area
end

local UpdateProgressBar
do
-- Barre de progression du scan : composants 0-5 %, lecture des lots 5-90 % (d'après la taille des catégories au
-- dernier scan), vérification des annonces 90-100 %. Le temps restant est extrapolé du temps écoulé.
local function ScanProgress()
    if not scanning then return nil end
    if progress.phase == "mats" then return 0.02 end
    if progress.phase == "info" then return 0.90 end
    if progress.phase == "verify" then
        local t = progress.total > 0 and math.min(1, (progress.idx - 1) / progress.total) or 0
        return 0.90 + 0.10 * t
    end
    local expected, read = 0, 0
    for _, job in ipairs(SCAN_JOBS) do
        if not job.skipped then
            local r = lotsByJob[job.key] and #lotsByJob[job.key] or 0
            local e = (type(SDEDB.jobLots) == "table" and SDEDB.jobLots[job.key])
                or (DEFAULT_JOB_LOTS[job.group] and math.floor(DEFAULT_JOB_LOTS[job.group] / (job.bands or 1))) or 500
            if job.done then e = r end
            expected = expected + math.max(e, r)
            read = read + r
        end
    end
    if expected <= 0 then return 0.05 end
    return 0.05 + 0.85 * math.min(1, read / expected)
end

local progressBar = CreateFrame("StatusBar", "SDEProgress", ui)
progressBar:SetSize(230, 16)
progressBar:SetPoint("TOPRIGHT", -14, -35)
progressBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
progressBar:SetStatusBarColor(0.95, 0.75, 0.15)     -- doré, comme les barres d'expérience de métier
progressBar:SetMinMaxValues(0, 1)
progressBar:SetValue(0)
local progressBg = progressBar:CreateTexture(nil, "BACKGROUND")
progressBg:SetAllPoints(progressBar)
progressBg:SetColorTexture(0, 0, 0, 0.55)
local progressBorder = Skin.TryFrame("Frame", nil, progressBar, BackdropTemplateMixin and "BackdropTemplate" or nil)
if progressBorder and progressBorder.SetBackdrop then
    progressBorder:SetPoint("TOPLEFT", -3, 3)
    progressBorder:SetPoint("BOTTOMRIGHT", 3, -3)
    progressBorder:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    progressBorder:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
end
local progressText = progressBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
progressText:SetPoint("CENTER", progressBar, "CENTER", 0, 0)
progressText:SetText("Ouvrez l'HDV")

UpdateProgressBar = function()
    local p = ScanProgress()
    if p then
        progressBar:SetValue(p)
        local elapsed = GetTime() - (progress.startedAt or GetTime())
        if p >= 0.1 and elapsed > 2 then
            progressText:SetText(string.format("Scan %d %% · ~%d s", math.floor(p * 100), math.ceil(math.max(0, elapsed / p - elapsed))))
        else
            progressText:SetText(string.format("Scan %d %%", math.floor(p * 100)))
        end
    elseif progress.phase == "interrupted" then
        progressBar:SetValue(0)
        progressText:SetText("Scan interrompu")
    elseif progress.phase == "done" then
        progressBar:SetValue(1)
        progressText:SetText(string.format("Terminé en %d s", math.floor((stats.seconds or 0) + 0.5)))
    else
        progressBar:SetValue(0)
        progressText:SetText(ahOpen and "Prêt" or "Ouvrez l'HDV")
    end
end
end

-- ---------------------------------------------------------------------------
-- Mode Auto : un scan relancé 10 s après la fin du précédent, tant que la case est cochée et l'HDV ouvert.
-- Alerte (son + icône qui clignote dans la barre des tâches + ligne dans le chat) pour chaque offre encore jamais vue.
-- Pause pendant un choix ou un achat. Les achats restent manuels (le jeu exige un clic).
-- ---------------------------------------------------------------------------
buyCtl.AUTO_DELAY = 10                                -- par défaut ; /sde auto N (2 à 60 s) le change
function buyCtl.Delay()
    local d = tonumber(SDEDB and SDEDB.autoDelay)
    return (d and d >= 2 and d <= 60) and d or buyCtl.AUTO_DELAY
end
buyCtl.autoToken = 0
buyCtl.autoSeen = {}

function buyCtl.DealKey(deal)
    return tostring(deal.key or deal.link) .. ":" .. tostring(deal.buyout)
end

function buyCtl.MarkSeen()
    buyCtl.autoSeen = {}
    for _, deal in ipairs(verified) do buyCtl.autoSeen[buyCtl.DealKey(deal)] = true end
end

function buyCtl.AutoBusy()
    if scanning or purchase or (pending and pending.kind == "item") then return true end
    if StaticPopup_Visible and StaticPopup_Visible("SDE_CONFIRM_BUY") then return true end
    return buyCtl.lastClick and (GetTime() - buyCtl.lastClick) < 15
end

function buyCtl.ScheduleAuto(delay)
    buyCtl.autoToken = buyCtl.autoToken + 1
    local token = buyCtl.autoToken
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(delay, function()
        if token ~= buyCtl.autoToken or not buyCtl.auto or not ahOpen then return end
        if buyCtl.AutoBusy() then return buyCtl.ScheduleAuto(2) end
        Log("mode Auto : nouveau scan")
        StartScan()
    end)
end

function buyCtl.OnScanDone()
    if not buyCtl.auto or not ahOpen then return end
    local fresh = {}
    for _, deal in ipairs(verified) do
        if not buyCtl.autoSeen[buyCtl.DealKey(deal)] then fresh[#fresh + 1] = deal end
    end
    buyCtl.MarkSeen()
    if #fresh > 0 then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081, "Master")
        if FlashClientIcon then pcall(FlashClientIcon) end
        for i = 1, math.min(#fresh, 3) do
            local d = fresh[i]
            print(string.format("|cff00ff00SDE|r : nouvelle offre %s pour %s, gain %s", tostring(d.link or d.name),
                FormatMoney(d.buyout or 0), FormatMoney(d.net or 0)))
        end
        if #fresh > 3 then print(string.format("|cff00ff00SDE|r : et %d autre(s)", #fresh - 3)) end
        Log(string.format("mode Auto : %d nouvelle(s) offre(s)", #fresh))
    end
    buyCtl.ScheduleAuto(buyCtl.Delay())
end

function buyCtl.SetAuto(on)
    buyCtl.auto = on and true or false
    buyCtl.autoToken = buyCtl.autoToken + 1           -- annule un scan programmé
    if buyCtl.auto then
        buyCtl.MarkSeen()                              -- les offres déjà affichées ne déclenchent pas d'alerte
        if ahOpen and not scanning then buyCtl.ScheduleAuto(buyCtl.Delay()) end
        selectedText:SetText(string.format("Mode Auto : un scan %d s après la fin du précédent, alerte à chaque nouvelle offre.", buyCtl.Delay()))
    else
        selectedText:SetText("Mode Auto arrêté.")
    end
    Log("mode Auto " .. (buyCtl.auto and "activé" or "arrêté"))
end

do  -- variables locales de l'interface isolées (limite Lua de 200 variables locales par fichier)
local refreshBtn = CreateFrame("Button", "SDERefreshBtn", ui, "UIPanelButtonTemplate")
refreshBtn:SetSize(112, 22)
refreshBtn:SetPoint("TOPLEFT", Skin.left, -32)
refreshBtn:SetText("Scan complet")
refreshBtn:SetScript("OnClick", function() StartScan() end)

-- relit seulement les offres affichées (rapide) : retire celles déjà vendues
local recheckBtn = CreateFrame("Button", "SDERecheckBtn", ui, "UIPanelButtonTemplate")
recheckBtn:SetSize(100, 22)
recheckBtn:SetPoint("LEFT", refreshBtn, "RIGHT", 4, 0)
recheckBtn:SetText("Revérifier")
recheckBtn:SetScript("OnClick", function() RecheckShown() end)

-- case « Auto » : rescan toutes les 10 s après la fin du précédent, alerte sur les nouvelles offres
buyCtl.autoCb = CreateFrame("CheckButton", "SDEAutoCheck", ui, "UICheckButtonTemplate")
buyCtl.autoCb:SetSize(24, 24)
buyCtl.autoCb:SetPoint("LEFT", recheckBtn, "RIGHT", 8, 0)
buyCtl.autoCb:SetChecked(false)
buyCtl.autoCb:SetScript("OnClick", function(self) buyCtl.SetAuto(self:GetChecked()) end)
buyCtl.autoCb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Mode Auto")
    GameTooltip:AddLine(string.format("Relance un scan %d s après la fin du précédent, tant que l'HDV est ouvert (/sde auto 3 pour changer le délai).", buyCtl.Delay()), 1, 1, 1, true)
    GameTooltip:AddLine("Nouvelle offre : son, icône de WoW qui clignote, ligne dans le chat.", 1, 1, 1, true)
    GameTooltip:AddLine("Les achats restent manuels (double-clic).", 1, 1, 1, true)
    GameTooltip:Show()
end)
buyCtl.autoCb:SetScript("OnLeave", function() GameTooltip:Hide() end)
buyCtl.autoLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
buyCtl.autoLabel:SetPoint("LEFT", buyCtl.autoCb, "RIGHT", 0, 1)
buyCtl.autoLabel:SetText("Auto")


-- Réglage « Gain min » : trois champs or / argent / cuivre, validés par Entrée (ou en quittant le champ)
local profitLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
profitLabel:SetPoint("TOPLEFT", Skin.left + 2, -66)
profitLabel:SetText("Gain minimum")

local function ReadProfitFields()
    local g = tonumber(profitFields.g:GetText()) or 0
    local sv = tonumber(profitFields.s:GetText()) or 0
    local c = tonumber(profitFields.c:GetText()) or 0
    return g * 10000 + sv * 100 + c
end

local function CommitProfitFields()
    local value = ReadProfitFields()
    if value ~= GetMinProfit() then ApplyMinProfit(value) else RefreshProfitControl() end
end

local prevField = profitLabel
for _, spec in ipairs({ { "g", 4, Skin.GOLD, 38 }, { "s", 2, Skin.SILVER, 24 }, { "c", 2, Skin.COPPER, 24 } }) do
    local key, maxLetters, unitText, width = spec[1], spec[2], spec[3], spec[4]
    local box = CreateFrame("EditBox", "SDEProfit" .. key, ui, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetPoint("LEFT", prevField, "RIGHT", prevField == profitLabel and 12 or 6, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(maxLetters)
    box:SetJustifyH("RIGHT")
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)   -- la perte de focus valide
    box:SetScript("OnEscapePressed", function(self) self._cancel = true; self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self)
        if self._cancel then self._cancel = nil; RefreshProfitControl() else CommitProfitFields() end
    end)
    box:SetScript("OnTabPressed", function()
        local order = { g = "s", s = "c", c = "g" }
        profitFields[order[key]]:SetFocus()
    end)
    profitFields[key] = box
    local unit = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    unit:SetPoint("LEFT", box, "RIGHT", 1, 0)
    unit:SetText(unitText)
    prevField = unit
end
RefreshProfitControl()

-- Qualités : décocher masque tout de suite et ne sera plus lu au prochain scan ; cocher demande un « Scan complet »
local qualLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
qualLabel:SetPoint("LEFT", prevField, "RIGHT", 22, 0)
qualLabel:SetText("Qualités")
local prevQ = qualLabel
for _, spec in ipairs({ { 2, "|cff1eff00Vert|r" }, { 3, "|cff0070ddBleu|r" }, { 4, "|cffa335eeÉpique|r" } }) do
    local quality, text = spec[1], spec[2]
    local cb = CreateFrame("CheckButton", "SDEQuality" .. quality, ui, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("LEFT", prevQ, "RIGHT", prevQ == qualLabel and 6 or 4, 0)
    cb:SetChecked(QualityOn(quality))
    cb:SetScript("OnClick", function(self)
        SDEDB.qualities = type(SDEDB.qualities) == "table" and SDEDB.qualities or {}
        local on = self:GetChecked() and true or false
        SDEDB.qualities[quality] = on
        if on then
            selectedText:SetText("Qualité ajoutée : cliquez sur « Scan complet » pour la lire.")
        else
            selectedText:SetText("Qualité retirée : masquée tout de suite, ignorée au prochain scan.")
        end
        RebuildRows()
        RefreshView()
    end)
    local label = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", cb, "RIGHT", 0, 1)
    label:SetText(text)
    qualityChecks[quality] = cb
    prevQ = label
end

-- Aide : la légende des colonnes et les commandes, dans une infobulle (au lieu d'un paragraphe permanent)
local help = CreateFrame("Button", "SDEHelpBtn", ui)
help:SetSize(22, 22)
help:SetPoint("TOPRIGHT", -14, -62)
help:SetNormalTexture("Interface\\FriendsFrame\\InformationIcon")
help:SetHighlightTexture("Interface\\FriendsFrame\\InformationIcon-Highlight", "ADD")
help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Safe Disenchantment (SDE)")
    GameTooltip:AddLine("Objets en achat immédiat dont le désenchantement rapporte plus que le prix.", 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Gain", "gain moyen après 5 % de frais", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("%", "gain ÷ prix d'achat", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Pire cas", "si le désenchantement tombe au plus bas", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Risque", "chance de revendre à perte", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine("Les tirages rares (10 % ou moins) ne sont jamais comptés au-dessus des autres.", 0.7, 0.7, 0.7, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Double-clic", "achat immédiat", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Clic", "vérifier, puis « Acheter »", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Titre de colonne", "trier", 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("/sde bilan · /sde debug · /sde profit 2g · /sde auto 3 · /sde minimap · /sde tooltip", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
help:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Colonnes : x (depuis la gauche de la ligne), largeur, justification
local COLS = {
    name  = { 26,  284, "LEFT"  },
    buy   = { 312,  92, "RIGHT" },
    net   = { 406,  92, "RIGHT" },
    pct   = { 500,  44, "RIGHT" },
    worst = { 546,  92, "RIGHT" },
    risk  = { 642,  54, "RIGHT" },
}
local HEADERS = { name = "Objet", buy = "Prix", net = "Gain", pct = "%", worst = "Pire cas", risk = "Risque" }

-- Titres cliquables : premier clic = croissant, clic suivant = décroissant (flèche à côté du titre trié)
local headerTexts = {}
local function RefreshHeaders()
    for key, h in pairs(headerTexts) do
        local arrow = ""
        if sortKey == key then
            arrow = sortDir > 0 and " |TInterface\\Buttons\\Arrow-Up-Up:12:12|t" or " |TInterface\\Buttons\\Arrow-Down-Up:12:12|t"
        end
        h:SetText(HEADERS[key] .. arrow)
    end
end

do
    -- bande des titres : léger dégradé sombre en haut de la liste
    local band = Skin.list:CreateTexture(nil, "ARTWORK")
    band:SetPoint("TOPLEFT", Skin.list, "TOPLEFT", 3, -3)
    band:SetPoint("TOPRIGHT", Skin.list, "TOPRIGHT", -3, -3)
    band:SetHeight(20)
    band:SetColorTexture(0, 0, 0, 0.45)
end
for key, col in pairs(COLS) do
    local btn = CreateFrame("Button", "SDEHeader" .. key, ui)
    btn:SetPoint("TOPLEFT", Skin.list, "TOPLEFT", 6 + col[1], -5)
    btn:SetSize(col[2], 16)
    btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local h = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetAllPoints(btn)
    h:SetJustifyH(col[3])
    headerTexts[key] = h
    btn:SetScript("OnClick", function()
        if sortKey == key then sortDir = -sortDir else sortKey, sortDir = key, 1 end
        SDEDB.sortKey, SDEDB.sortDir = sortKey, sortDir
        RefreshHeaders()
        RebuildRows()
    end)
end
RefreshHeaders()

do
local scroll = CreateFrame("ScrollFrame", "SDEScroll", ui, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", Skin.list, "TOPLEFT", 6, -26)
scroll:SetPoint("BOTTOMRIGHT", Skin.list, "BOTTOMRIGHT", -26, 4)

content = CreateFrame("Frame", "SDEContent", scroll)
content:SetSize(WINDOW_WIDTH - 50, MAX_DISPLAY_ITEMS * ROW_HEIGHT)
scroll:SetScrollChild(content)

for i = 1, MAX_DISPLAY_ITEMS do
    local row = CreateFrame("Button", "SDERow" .. i, content)
    row:SetSize(WINDOW_WIDTH - 50, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    if i % 2 == 0 then                                   -- une ligne sur deux légèrement éclaircie
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints(row)
        stripe:SetColorTexture(1, 1, 1, 0.035)
    end
    local icon = row:CreateTexture(nil, "ARTWORK")      -- icône de l'objet
    icon:SetSize(ROW_HEIGHT - 4, ROW_HEIGHT - 4)
    icon:SetPoint("LEFT", 2, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon = icon

    for key, col in pairs(COLS) do
        local fs = row:CreateFontString(nil, "OVERLAY", key == "name" and "GameFontHighlight" or "GameFontHighlightSmall")
        fs:SetPoint("LEFT", col[1], 0)
        fs:SetWidth(col[2])
        fs:SetJustifyH(col[3])
        fs:SetWordWrap(false)
        row[key] = fs
    end

    row:SetScript("OnEnter", function(self, ...)
        -- souris sur une offre : lectures en pause 1,5 s, pour que le clic d'achat trouve l'HDV libre
        if self.deal then buyCtl.holdUntil = math.max(buyCtl.holdUntil, GetTime() + 1.5) end
        return ShowDealTooltip(self, ...)
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local sel = row:CreateTexture(nil, "BACKGROUND")
    sel:SetAllPoints(row)
    sel:SetColorTexture(1, 0.82, 0, 0.22)               -- ligne sélectionnée en surbrillance
    sel:Hide()
    row.sel = sel
    row:SetScript("OnClick", function(self)
        if self.deal then SelectDeal(self.deal) end
    end)
    row:SetScript("OnDoubleClick", function(self)
        if self.deal then QuickBuy(self.deal) end
    end)
    row:Hide()
    rows[i] = row
end
end

-- Bas de fenêtre : retour d'action (au-dessus), état du scan (en dessous), bouton d'achat à droite
selectedText = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
selectedText:SetPoint("BOTTOMLEFT", 16, 30)
selectedText:SetWidth(WINDOW_WIDTH - 170)
selectedText:SetJustifyH("LEFT")
selectedText:SetWordWrap(false)
selectedText:SetText("Double-clic : achat immédiat · clic : vérifier, puis « Acheter »")

statusText = ui:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
statusText:SetPoint("BOTTOMLEFT", 16, 12)
statusText:SetWidth(WINDOW_WIDTH - 170)
statusText:SetJustifyH("LEFT")
statusText:SetWordWrap(false)
statusText:SetText("Ouvrez l'HDV pour lancer le scan.")

buyBtn = CreateFrame("Button", "SDEBuyBtn", ui, "UIPanelButtonTemplate")
buyBtn:SetSize(130, 26)
buyBtn:SetPoint("BOTTOMRIGHT", -12, 14)
buyBtn:SetText("Acheter")
buyBtn:Disable()
buyBtn:SetScript("OnClick", BuySelected)

-- ---------------------------------------------------------------------------
-- Initialisation, événements, commandes
-- ---------------------------------------------------------------------------
local initialized = false
-- Recherches des autres addons (Auctionator, ForeverProfiteer, Disenchantry…) ou de l'HDV lui-même.
-- Seules les recherches de type « parcourir » remplacent la liste que SDE lit pendant son scan : SDE s'arrête alors
-- proprement (offres déjà vérifiées gardées) au lieu de lire une liste qui n'est pas la sienne.
-- Les recherches d'un objet précis (onglet Vendre de l'HDV, fiche d'un objet) ne touchent pas cette liste, et SDE
-- ne lit une réponse d'objet ou de composant que si elle porte sur l'objet qu'il a demandé : rien à faire pour elles
-- (au pire, la réponse attendue n'arrive pas et l'attente expire comme d'habitude).
local function InstallForeignQueryHooks()
    if buyCtl.hooked or not hooksecurefunc or type(C_AuctionHouse) ~= "table" then return end
    buyCtl.hooked = true
    for _, name in ipairs({ "SendBrowseQuery", "SearchForItemKeys", "SearchForFavorites", "RequestMoreBrowseResults" }) do
        if type(C_AuctionHouse[name]) == "function" then
            hooksecurefunc(C_AuctionHouse, name, function()
                if buyCtl.own or not ahOpen or not scanning then return end
                Log("recherche d'un autre addon ou de l'HDV (" .. name .. ") : scan de SDE arrêté")
                stats.seconds = GetTime() - (stats.startedAt or GetTime())
                StopScan()
                progress.phase = "interrupted"
                RefreshView()
                SetStatus("Scan interrompu par une autre recherche à l'HDV : offres vérifiées gardées. « Scan complet » pour relancer.")
            end)
        end
    end
end

local function Init()
    if initialized then return end
    initialized = true
    InstallForeignQueryHooks()
    -- données sauvegardées : un fichier abîmé ou modifié à la main ne doit jamais bloquer l'addon
    if type(SDEDB) ~= "table" then SDEDB = {} end
    for _, k in ipairs({ "ledger", "matHist", "jobLots", "qualities" }) do
        if SDEDB[k] ~= nil and type(SDEDB[k]) ~= "table" then SDEDB[k] = nil end
    end
    if SDEDB.matHistT ~= nil and type(SDEDB.matHistT) ~= "number" then SDEDB.matHistT = nil end
    SDEDB.levelBands = nil         -- 1.34.0 : repli enregistré à tort sur Forever, on repart des tranches
    -- 1.35.3 : un résultat de désenchantement impossible pour l'objet acheté (attribué par erreur avant ce contrôle)
    -- est retiré du bilan ; l'achat redevient « pas encore désenchanté »
    if type(SDEDB.ledger) == "table" then
        for _, e in ipairs(SDEDB.ledger) do
            if type(e) == "table" and type(e.got) == "table" and not ResultFits(e, e.got) then
                e.got, e.real, e.how = nil, nil, nil
            end
        end
    end
    SDEDB.bandsOff = nil           -- 1.35.0 : idem (tranche « 61+ » prise à tort pour un filtre ignoré)
    if SDEDB.bandsDisabled ~= nil and SDEDB.bandsDisabled ~= true then SDEDB.bandsDisabled = nil end
    if SDEDB.bandHits ~= nil and type(SDEDB.bandHits) ~= "table" then SDEDB.bandHits = nil end
    if SDEDB.minimapAngle ~= nil and type(SDEDB.minimapAngle) ~= "number" then SDEDB.minimapAngle = nil end
    if SDEDB.minimapHidden ~= nil and type(SDEDB.minimapHidden) ~= "boolean" then SDEDB.minimapHidden = nil end
    if SDEDB.tooltipOff ~= nil and type(SDEDB.tooltipOff) ~= "boolean" then SDEDB.tooltipOff = nil end
    if SDEDB.autoDelay ~= nil and not (type(SDEDB.autoDelay) == "number" and SDEDB.autoDelay >= 2 and SDEDB.autoDelay <= 60) then SDEDB.autoDelay = nil end
    SDEDB.profile = nil                 -- réglage d'anciennes versions, sans effet
    for id, list in pairs(SDEDB.matHist or {}) do
        local clean = {}
        if type(list) == "table" then
            for _, v in ipairs(list) do if type(v) == "number" and v > 0 then clean[#clean + 1] = v end end
        end
        SDEDB.matHist[id] = #clean > 0 and clean or nil
    end
    if SDEDB.ledger then
        local clean = {}
        for _, e in ipairs(SDEDB.ledger) do if type(e) == "table" then clean[#clean + 1] = e end end
        SDEDB.ledger = clean
    end
    RefreshProfitControl()
    for q, cb in pairs(qualityChecks) do cb:SetChecked(QualityOn(q)) end
    if SDEDB.sortKey and SORT_VALUE[SDEDB.sortKey] then
        sortKey, sortDir = SDEDB.sortKey, (SDEDB.sortDir == -1) and -1 or 1
    end
    RefreshHeaders()
    RefreshView()
end

local SDE = CreateFrame("Frame", "SDEFrame", UIParent)

local progressTick = 0
SDE:SetScript("OnUpdate", function(_, elapsed)
    progressTick = progressTick + elapsed
    if progressTick >= 0.25 then                    -- barre de progression : 4 mises à jour par seconde suffisent
        progressTick = 0
        if ui:IsShown() then UpdateProgressBar() end
    end
    for i = #timers, 1, -1 do
        local t = timers[i]
        t.remaining = t.remaining - elapsed
        if t.remaining <= 0 then
            table.remove(timers, i)
            t.fn()
        end
    end
end)

for _, event in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "REPLICATE_ITEM_LIST_UPDATE",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_ADDED",
    "AUCTION_HOUSE_PURCHASE_COMPLETED",
    "BID_ADDED",
    "AUCTION_HOUSE_SHOW_ERROR",
    "AUCTION_HOUSE_SHOW_NOTIFICATION",
    "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
    "UI_ERROR_MESSAGE",
    "CHAT_MSG_SYSTEM",
    "UNIT_SPELLCAST_SENT",
    "UNIT_SPELLCAST_SUCCEEDED",
    "ITEM_LOCK_CHANGED",
    "LOOT_READY",
    "LOOT_OPENED",
}) do
    pcall(SDE.RegisterEvent, SDE, event)   -- un nom d'événement inconnu du client ne doit pas bloquer l'addon
end

SDE:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
    -- journal : seulement les événements utiles au diagnostic (les centaines de pages et de réponses de l'HDV le
    -- noyaient et chassaient les lignes de désenchantement des 300 lignes gardées)
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" or event == "AUCTION_HOUSE_PURCHASE_COMPLETED"
        or event == "BID_ADDED" or event == "AUCTION_HOUSE_SHOW_ERROR" then
        Log("événement: " .. event)
    end
    -- messages autour d'un achat (10 s) : journalisés pour comprendre les achats sans réponse
    if (event == "AUCTION_HOUSE_SHOW_NOTIFICATION" or event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION"
        or event == "UI_ERROR_MESSAGE" or event == "CHAT_MSG_SYSTEM") and GetTime() - buyCtl.lastBuyAt < 10 then
        Log("achat, message: " .. event .. " " .. tostring(arg1) .. " " .. tostring(arg2))
    end
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then Init() end

    elseif event == "PLAYER_LOGIN" then
        Init()

    elseif event == "AUCTION_HOUSE_SHOW" then
        Init()
        ahOpen = true
        DockWindow()
        ui:Show()
        StartScan()

    elseif event == "AUCTION_HOUSE_CLOSED" then
        -- état instantané : rien n'est conservé une fois l'HDV fermé
        ahOpen = false
        if StaticPopup_Hide then StaticPopup_Hide("SDE_CONFIRM_BUY") end   -- plus d'achat possible HDV fermé
        StopScan()
        lotsByJob, candidates, verified = {}, {}, {}
        selectedDeal, selectedAuction, purchase, lastBought = nil, nil, nil, nil
        buyBtn:Disable()
        RefreshView()
        ui:Hide()

    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        FlushQueue()

    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        -- scan complet lancé par un autre addon (AHPrice) : SDE attend qu'il ait fini (5 s sans nouvelle donnée)
        if GetTime() >= buyCtl.holdUntil then Log("scan complet d'un autre addon : SDE en pause") end
        buyCtl.holdUntil = math.max(buyCtl.holdUntil, GetTime() + 5)

    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        if pending and pending.kind == "browse" then
            Resolve(pending, ReadBrowseEntries(pending.key, event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", arg1))
        end

    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        Answer("commodity", arg1, function() return ReadCheapestCommodity(arg1) end)

    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        if arg1 then
            local full = not C_AuctionHouse.HasFullItemSearchResults or C_AuctionHouse.HasFullItemSearchResults(arg1)
            if not full and pending and pending.kind == "item" and pending.key == KeyString(arg1) and not pending.more
                and C_AuctionHouse.RequestMoreItemSearchResults then
                pending.more = true                  -- liste partielle : on demande la suite avant de choisir l'annonce
                buyCtl.Own(function() C_AuctionHouse.RequestMoreItemSearchResults(arg1) end)
            else
                Answer("item", KeyString(arg1), function() return ReadBestAuction(queryDeal) end)
            end
        end

    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" or event == "BID_ADDED" then
        local late = buyCtl.late
        buyCtl.late = nil
        if not purchase and late and GetTime() - late.t < 15 then
            -- confirmation arrivée après l'expiration : l'achat a bien eu lieu, il entre au bilan
            pcall(RecordPurchase, late.p.deal, late.p.price)
            Log("achat confirmé en retard : ajouté au bilan")
            SetStatus("Achat confirmé (en retard) : ajouté au bilan.")
        end
        if purchase then
            pcall(RecordPurchase, purchase.deal, purchase.price)   -- le journal ne doit jamais bloquer l'achat
            lastBought = { key = purchase.deal.key, price = purchase.price }
            purchase.bought = true
            FinishPurchase(purchase, "Achat effectué.")
        end

    elseif event == "UNIT_SPELLCAST_SENT" then
        if arg1 == "player" and arg4 == DISENCHANT_SPELL then pcall(OnDisenchantCast, arg2, "SENT") end

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg1 == "player" and arg3 == DISENCHANT_SPELL then pcall(OnDisenchantCast, nil, "SUCCEEDED") end

    elseif event == "ITEM_LOCK_CHANGED" then
        pcall(OnItemLock, arg1, arg2)

    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        if deTrack.pending then pcall(OnLootOpened) end

    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if purchase then
            lastBought = nil
            purchase.refused = true
            FinishPurchase(purchase, "L'HDV a refusé l'achat (annonce vendue ou fonds insuffisants).")
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Infobulle des objets : désenchanter ou vendre au PNJ ? (même table et mêmes prix que le scan, 5 % de frais déduits)
-- Calcul seulement à l'ouverture d'une infobulle ; rien n'est enregistré. /sde tooltip pour masquer.
-- ---------------------------------------------------------------------------
Tip.ICON_DE   = "|TInterface\\Icons\\INV_Enchant_Disenchant:14:14:0:0:64:64:5:59:5:59|t"
Tip.ICON_SELL = "|TInterface\\Icons\\INV_Misc_Coin_02:14:14:0:0:64:64:5:59:5:59|t"

function Tip.Text(link)
    if not link or (SDEDB and SDEDB.tooltipOff) then return nil end
    local _, _, quality, ilvl, _, _, _, _, equipLoc, _, sellPrice, classID = GetItemInfo(link)
    if not (quality and quality >= 2 and quality <= 4 and ilvl) then return nil end
    if classID ~= 2 and classID ~= 4 then return nil end
    if not equipLoc or equipLoc == "" or EXCLUDED_EQUIP[equipLoc] then return nil end
    if C_Item and C_Item.IsCosmeticItem and C_Item.IsCosmeticItem(link) then return nil end
    local useHist = true                                   -- aucun prix relevé depuis la connexion ?
    for _, v in pairs(matPrices) do if (tonumber(v) or 0) > 0 then useHist = false; break end end
    Tip.history = true                                     -- composant sans prix de session : médiane des visites
    local ok, list = pcall(Outcomes, quality, ilvl, classID == 2)
    Tip.history = false
    if SDE_TESTING and not ok then print("TIPERR", list) end
    if not ok or not list then return nil end
    local ev, worst = Summarize(list)
    if not ev or ev <= 0 then return nil end
    local sell = tonumber(sellPrice) or 0
    local text
    -- désenchanter seulement si ça rapporte nettement plus (≥ 10 %) que le PNJ : il faut encore revendre les composants
    if ev >= sell * 1.1 then
        text = Tip.ICON_DE .. " |cff1eff00Désenchanter|r : " .. FormatMoney(ev)
        if quality == 2 and worst and worst < ev then text = text .. " |cff9d9d9d(pire " .. FormatMoney(worst) .. "|cff9d9d9d)|r" end
        if sell > 0 then text = text .. " |cff9d9d9d· PNJ|r " .. FormatMoney(sell) end
    else
        text = Tip.ICON_SELL .. " |cffffd100Vendre au PNJ|r : " .. FormatMoney(sell) .. " |cff9d9d9d· désench.|r " .. FormatMoney(ev)
    end
    if useHist and SDEDB and SDEDB.matHistT and date then
        text = text .. " |cff9d9d9d(prix du " .. date("%d/%m", SDEDB.matHistT) .. ")|r"
    end
    return text
end

function Tip.AddLine(tt, show)
    if not (tt and tt.GetItem and tt.AddLine) then return end
    local ok, text = pcall(function()
        local _, link = tt:GetItem()
        return Tip.Text(link)
    end)
    if SDE_TESTING and not ok then print("TIPERR", text) end
    if ok and text then
        tt:AddLine(text)
        if show and tt.Show then tt:Show() end
    end
end

function Tip.Install()
    if Tip.installed then return end
    Tip.installed = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
        and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) Tip.AddLine(tt, false) end)
    else
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
            if tt and tt.HookScript then tt:HookScript("OnTooltipSetItem", function(self) Tip.AddLine(self, true) end) end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Bouton de la minicarte : clic = bilan / debug (onglets), clic maintenu + glisser = déplacement le long du bord
-- ---------------------------------------------------------------------------
local minimapButton
local function PlaceMinimapButton()
    if not minimapButton then return end
    local angle = math.rad(SDEDB.minimapAngle or 210)
    local r = (tonumber(Minimap:GetWidth()) or 140) / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then return end
    local b = CreateFrame("Button", "SDEMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel((tonumber(Minimap:GetFrameLevel()) or 1) + 8)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Enchant_Disenchant")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function()
        if debugFrame and debugFrame:IsShown() then debugFrame:Hide() else ShowDebug(BuildBilanText, "SDE bilan") end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            if not (mx and px and scale and scale > 0) then return end
            local dx, dy = px / scale - mx, py / scale - my
            if dx == 0 and dy == 0 then return end
            SDEDB.minimapAngle = math.deg((math.atan2 or atan2)(dy, dx)) % 360
            PlaceMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Safe Disenchantment")
        GameTooltip:AddLine("Clic : bilan et debug", 1, 1, 1)
        GameTooltip:AddLine("Clic maintenu : déplacer", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    minimapButton = b
    PlaceMinimapButton()
    if SDEDB.minimapHidden then b:Hide() end
end
do  -- créé à la connexion, une fois SDEDB chargé ; une erreur ici ne doit jamais bloquer le reste de l'addon
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        if type(SDEDB) ~= "table" then return end
        local ok, err = pcall(CreateMinimapButton)
        if not ok then Log("bouton de la minicarte indisponible : " .. tostring(err)) end
        ok, err = pcall(Tip.Install)
        if not ok then Log("infobulle des objets indisponible : " .. tostring(err)) end
    end)
end

SLASH_SDE1 = "/sde"
SlashCmdList["SDE"] = function(msg)
    local cmd, arg = tostring(msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "debug" then
        ShowDebug()
    elseif cmd == "bilan" then
        if arg:lower() == "reset" then
            print("|cff00ff00SDE|r : " .. BuildBilanText("reset"))
        else
            ShowDebug(BuildBilanText, "SDE bilan")
        end
    elseif cmd == "auto" then
        local n = tonumber(arg)
        if n and n >= 2 and n <= 60 then
            SDEDB.autoDelay = math.floor(n + 0.5)
            print(string.format("|cff00ff00SDE|r : mode Auto, %d s entre la fin d'un scan et le suivant", SDEDB.autoDelay))
        else
            print(string.format("|cff00ff00SDE|r : mode Auto, %d s entre deux scans. Usage : /sde auto 2 à 60 (secondes)", buyCtl.Delay()))
        end
    elseif cmd == "tooltip" then
        SDEDB.tooltipOff = not SDEDB.tooltipOff
        print("|cff00ff00SDE|r : valeur de désenchantement dans les infobulles " .. (SDEDB.tooltipOff and "masquée (/sde tooltip pour la réafficher)" or "affichée"))
    elseif cmd == "minimap" then
        SDEDB.minimapHidden = not SDEDB.minimapHidden
        if not minimapButton then CreateMinimapButton() end
        if minimapButton then
            if SDEDB.minimapHidden then minimapButton:Hide() else minimapButton:Show() end
        end
        print("|cff00ff00SDE|r : bouton de la minicarte " .. (SDEDB.minimapHidden and "masqué (/sde minimap pour le réafficher)" or "affiché"))
    elseif cmd == "ahprice" then
        ShowDebug(AHP.Dump, "SDE diagnostic AHPrice")
    elseif cmd == "profit" then
        local value = ParseMoney(arg)
        if not value then
            print("|cff00ff00SDE|r : usage /sde profit 50c, 1s ou 2g (gain net moyen minimum par achat)")
        else
            print("|cff00ff00SDE|r : gain net minimum = " .. FormatMoney(value))
            ApplyMinProfit(value)
        end
    else
        DockWindow()
        ui:Show()
        StartScan()
    end
end

SLASH_SDERESET1 = "/sdereset"
SlashCmdList["SDERESET"] = function()
    DockWindow()
    ui:Show()
end

-- Accès réservé aux tests automatiques (inactif en jeu)
if _G.SDE_TESTING then
    _G.SDE_API = {
        Outcomes = Outcomes, Summarize = Summarize, LossRisk = LossRisk, TooltipText = function(l) return Tip.Text(l) end,
        AHP = AHP,
        SetMats = function(prices, qty) matPrices, matQty = prices, qty or {} end,
        GetMatPrice = GetMatPrice, Exposure = Exposure, ExposureText = ExposureText,
        ComputeMatRefs = ComputeMatRefs, RecordMatHistory = RecordMatHistory, HistoryDepth = HistoryDepth,
        RecordPurchase = RecordPurchase, OnDisenchantCast = OnDisenchantCast, OnLootOpened = OnLootOpened, PrintBilan = function(a) print(BuildBilanText(a)) end,
        GetRef = function() return matRef, matAlert end,
    }
end
