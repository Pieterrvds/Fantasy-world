class_name Story
extends RefCounted
## Teksten en gebeurtenissen per plek. De feiten zijn echt, de wezens niet.
## foes: [soort, aantal]; boss: extra sterk wezen; magic: "heal" (waterval) of "gems" (kristallen).

const DAYS := {1: "Aankomst en het oosten", 2: "Het zuiden", 3: "Mogán en La Aldea", 4: "Het wilde westen", 5: "De drakenkust", 6: "Het noorden", 7: "De bergen en de hoofdstad", 0: "Onderweg ontdekt"}

const PLACES := {
	"luchthaven": {"tale": "Net geland. Op de parking wacht jullie camper, en iets gromt in de duinen.",
		"fact": "Deze luchthaven heet ook Gando. Ze opende in 1930 voor burgervluchten en is de drukste van de Canarische Eilanden."},
	"tufia": {"tale": "Uit de oude grotten kruipen hagedissen, wakker geworden door de motor.", "foes": [["hagedis", 3]],
		"fact": "Naast het vissersdorpje Tufia liggen huizen en grotten van de oude Canariërs, de bewoners van vóór de Spaanse verovering."},
	"aguimes": {"tale": "De klokken luiden vanzelf. Tibicenas sluipen door de steegjes.", "foes": [["tibicena", 4]],
		"fact": "Agüimes was eeuwenlang eigendom van de bisschop. Het oude centrum met zijn gekleurde huizen en kronkelstraatjes bleef mooi bewaard."},
	"vacas": {"tale": "De golvende rotsen fluisteren. Twee trollen bewaken de kloof.", "foes": [["trol", 1], ["tibicena", 2]],
		"fact": "De oranje golven in deze kloof zijn van vulkanische tufsteen. Regenwater sleep ze duizenden jaren lang uit."},
	"santalucia": {"tale": "Tussen de palmen en olijfbomen jaagt een roedel.", "foes": [["tibicena", 5]],
		"fact": "Bij Santa Lucía ligt de Fortaleza de Ansite. Daar gaven de laatste oude Canariërs zich in 1483 over aan de Spanjaarden."},
	"fataga": {"tale": "Een groene waterval stort in de palmenvallei. Het water geneest, maar de draken weten dat ook.", "magic": "heal", "foes": [["hagedis", 3]],
		"fact": "Fataga ligt in de vallei van de duizend palmbomen. In de buurt ligt Arteara, de grootste begraafplaats van de oude Canariërs, met honderden graven."},
	"maspalomas": {"tale": "Het zand beweegt! Reuzenhagedissen graven zich uit rond het geraamte van hun voorouder.", "foes": [["hagedis", 6]], "boss": ["hagedis", "Koningin van de Duinen", 5.0, 2.1],
		"fact": "De duinen van Maspalomas beslaan zo'n 400 hectare. Het zand komt uit de zee en bestaat voor een groot deel uit fijngemalen schelpen."},
	"ingles": {"tale": "De dijk is verlaten. Alleen gele ogen kijken terug.", "foes": [["tibicena", 4], ["hagedis", 1]],
		"fact": "Tot de jaren 60 was hier vooral leeg land. Na een internationale ontwerpwedstrijd uit 1961 groeide er een van de grootste badplaatsen van Spanje."},
	"amadores": {"tale": "Uit de turquoise baai klimmen zeehagedissen het strand op.", "foes": [["hagedis", 4]], "tint": Color(0.45, 0.85, 1.0),
		"fact": "Playa de Amadores is een aangelegd strand. Twee lange dammen vormen een hoefijzer, zodat het water er bijna altijd rustig is."},
	"puertomogan": {"tale": "Onder de bloemenbogen is het stil. Te stil.", "foes": [["tibicena", 5]],
		"fact": "Puerto de Mogán heet ook klein Venetië, door de bruggetjes over de kanalen tussen de haven en de huizen vol bougainville."},
	"azulejos": {"tale": "De regenboogrots gloeit en een magische waterval stort naar beneden. Rijd erheen om te genezen!", "magic": "heal", "foes": [["trol", 1]],
		"fact": "Los Azulejos kleurt groen, blauw en geel door mineralen. Heet water veranderde hier zo'n 14 miljoen jaar geleden de vulkanische as."},
	"laaldea": {"tale": "De serres ritselen. Iets groots heeft honger.", "foes": [["hagedis", 3], ["tibicena", 3]],
		"fact": "De boeren van La Aldea vochten ongeveer 300 jaar voor hun land. Pas in 1927 kregen ze gelijk."},
	"guigui": {"tale": "Niemand komt hier zomaar. De bewakers van het verborgen strand worden wakker.", "foes": [["trol", 2], ["hagedis", 2]],
		"fact": "Het strand van Güi-Güi bereik je alleen te voet of met de boot. Het ligt in een beschermd natuurgebied zonder verharde weg."},
	"elpuerto": {"tale": "Zwarte keien rollen vanzelf over het strand. Dat zijn geen keien.", "foes": [["trol", 1], ["hagedis", 2]],
		"fact": "Elk jaar op 11 september springt iedereen hier met kleren aan in de lagune om vis te vangen. Dat is de Fiesta del Charco."},
	"balcon": {"tale": "De rotsen onder jullie bewegen. De staart van de draak... is echt een draak!", "boss": ["draak", "Draak van El Balcón", 1.0, 1.0],
		"fact": "De getande kliffen die je vanaf dit uitkijkpunt ziet, heten in het echt ook de staart van de draak: la Cola del Dragón."},
	"charcoazul": {"tale": "Een blauwe waterval verlicht de kloof. Rust even uit, als dat lukt.", "magic": "heal", "foes": [["hagedis", 3]],
		"fact": "De Charco Azul bij El Risco is een natuurlijke poel onder een waterval. Na regen is hij op zijn mooist."},
	"faneque": {"tale": "Van de hoge klif rollen rotsblokken. Trollen!", "foes": [["trol", 2]],
		"fact": "Roque Faneque steekt ruim 1.000 meter boven de zee uit. Het is een van de hoogste zeekliffen van Europa."},
	"nieves": {"tale": "De witte haven baadt in maanlicht. Een roedel sluit de weg af.", "foes": [["tibicena", 6]],
		"fact": "Het kapelletje van Las Nieves bewaarde een Vlaams drieluik uit de 16e eeuw, toegeschreven aan de Antwerpse schilder Joos van Cleve."},
	"piscinas": {"tale": "In de lavapoelen drijven gloeiende schubben.", "foes": [["hagedis", 4]], "tint": Color(0.5, 0.9, 1.0),
		"fact": "Las Salinas in Agaete zijn natuurlijke zwembaden in de lava. Ondergrondse gangen verbinden ze met de zee."},
	"galdar": {"tale": "De geschilderde grot straalt licht uit. De koningen van vroeger waarschuwen jullie.", "foes": [["tibicena", 4], ["trol", 1]],
		"fact": "Gáldar was de zetel van de guanartemes, de koningen van het eiland. De Cueva Pintada is een grot met hun geometrische schilderingen."},
	"charcones": {"tale": "Golven slaan over de zwarte poelen. Zeehagedissen kruipen omhoog.", "foes": [["hagedis", 4]], "tint": Color(0.45, 0.8, 1.0),
		"fact": "Deze poelen ontstonden in een oude lavastroom. De branding sleep er kuilen in uit die bij vloed volstromen met zeewater."},
	"arucas": {"tale": "Paars licht schijnt door de ramen van de donkere kerk. De waterspuwers zijn weg...", "foes": [["tibicena", 7]], "tint": Color(0.75, 0.6, 1.4),
		"fact": "Aan de kerk van Arucas werd vanaf 1909 gebouwd met lokale blauwe steen. De laatste toren kwam pas in 1977 klaar."},
	"teror": {"tale": "De houten balkons kraken. Een trol zoekt zijn ontbijt.", "foes": [["trol", 1], ["tibicena", 3]],
		"fact": "Volgens het verhaal verscheen Maria hier in 1481 in een pijnboom. Elk jaar op 8 september komen duizenden pelgrims naar Teror."},
	"cruztejeda": {"tale": "Op de hoogste pas waait een ijzige wind. Witte tibicenas!", "foes": [["tibicena", 6]], "tint": Color(5.0, 5.2, 6.0),
		"fact": "Het stenen kruis van Tejeda staat bijna in het midden van het eiland, op zo'n 1.500 meter hoogte."},
	"juncos": {"tale": "Kampvuur, sterren en gehuil tussen de dennen.", "foes": [["tibicena", 5]],
		"fact": "De Canarische den overleeft bosbranden. Zijn dikke schors beschermt hem en uit de zwarte stam groeien weer groene naalden."},
	"becerra": {"tale": "De hele krater ligt aan jullie voeten. En de trollen ook.", "foes": [["trol", 2]],
		"fact": "Schrijver Miguel de Unamuno noemde dit landschap in 1910 een versteende storm. Sinds 2019 is een deel van deze bergen werelderfgoed."},
	"nublo": {"tale": "De heilige rots gloeit. De Trollenkoning staat op!", "foes": [["trol", 2]], "boss": ["trol", "Trollenkoning Nublo", 3.2, 1.7],
		"fact": "Roque Nublo is ongeveer 80 meter hoog en staat op 1.813 meter boven de zee. Voor de oude Canariërs was het een heilige plek."},
	"pico": {"tale": "Boven de wolken cirkelt een oude vuurdraak.", "boss": ["draak", "Draak van de Sneeuw", 1.15, 1.05], "tint": Color(1.6, 2.2, 3.4),
		"fact": "In de 17e eeuw werd hier sneeuw in diepe putten bewaard. Muilezels brachten het ijs naar Las Palmas. De hoogste top hiernaast is 1.956 meter."},
	"morro": {"tale": "Kijk door het stenen raam. Er kijkt iets terug.", "foes": [["trol", 1], ["tibicena", 3]],
		"fact": "La Ventana del Morro is een natuurlijk raam in de rots. Wind en regen maakten het gat waardoor je Roque Nublo kunt zien."},
	"laspalmas": {"tale": "De hoofdstad! Vecht je door de straten naar het plein van Santa Ana.", "foes": [["tibicena", 6], ["hagedis", 3]],
		"fact": "Las Palmas werd gesticht op 24 juni 1478 en is de grootste stad van de Canarische Eilanden."},
	"santaana": {"tale": "De acht honden van het plein komen tot leven, en de laatste draak daalt neer. Dit is het einde!", "final": true,
		"fact": "Op dit plein staan sinds de 19e eeuw echt acht hondenbeelden. De naam Canarias komt waarschijnlijk van canis, Latijn voor hond."},
	"bandama": {"tale": "De krater zit vol kristallen. Elk kristal is punten waard, maar ze worden bewaakt.", "magic": "gems", "foes": [["trol", 1], ["hagedis", 2]],
		"fact": "De krater van Bandama is ruim 200 meter diep en zo'n kilometer breed. De naam komt van de Vlaamse koopman Daniel van Damme."},
	"faro": {"tale": "De oude vuurtoren schijnt een veilig pad door de nacht.", "foes": [["hagedis", 2]],
		"fact": "De vuurtoren van Maspalomas brandt sinds 1 februari 1890. Hij is 56 meter hoog en werd ontworpen door Juan de León y Castillo."},
	"dedo": {"tale": "De afgebroken vinger zweeft weer boven de zee. Magie, of een waarschuwing?", "foes": [["hagedis", 3]], "tint": Color(0.5, 0.9, 1.1),
		"fact": "De Vinger van God was een dunne rotsnaald in zee. In november 2005 brak de punt af tijdens de tropische storm Delta."},
	"valeron": {"tale": "Uit de honderden holtes komt gegrom.", "foes": [["tibicena", 6]],
		"fact": "De Cenobio de Valerón telt zo'n 300 silo's in de rots. De oude Canariërs bewaarden er hun graan, goed beschermd en droog."},
	"mimbre": {"tale": "Mist hangt tussen de dennen van Tamadaba. Er stapt iets zwaars rond.", "foes": [["trol", 2]],
		"fact": "De dennen van Tamadaba vangen met hun lange naalden water uit de wolken. Zo drinkt het bos mist als het niet regent."},
}

const STATIONS := {
	"Vecindario": {
		"tip": "Rijd met de voorkant van de camper recht op een beest in. Hoe sneller je rijdt, hoe minder schade je zelf krijgt.",
		"fact": "Vlakbij ligt Pozo Izquierdo. Daar waait het zo hard dat de wereldtop van het windsurfen er elke zomer wedstrijden vaart.",
		"ask": "Welke sport is hier wereldberoemd dankzij de wind?", "options": ["Windsurfen", "Skiën", "Zwemmen"], "good": 0},
	"El Tablero": {
		"tip": "Laat het dakkanon tussen twee aanvallen even afkoelen. Korte salvo's zijn sterker dan blijven schieten.",
		"fact": "Dit dorp ligt vlak achter Maspalomas. Veel mensen die in de hotels aan de kust werken, wonen hier.",
		"ask": "Waar bestaat het duinzand van Maspalomas voor een groot deel uit?", "options": ["Vulkanische as", "Fijngemalen schelpen", "Zout"], "good": 1},
	"Arguineguín": {
		"tip": "Een kapotte camper herstel je gratis bij een magische waterval. Je vindt er een in Fataga, bij Los Azulejos en bij El Risco.",
		"fact": "Arguineguín is een echt vissersdorp. Elke dinsdag is er een grote markt aan de haven.",
		"ask": "Wat voor dorp was Arguineguín van oorsprong?", "options": ["Een mijnstadje", "Een vissersdorp", "Een kloosterdorp"], "good": 1},
	"Mogán": {
		"tip": "Trollen zijn traag. Blijf in beweging en ontwijk hun rotsblokken, die ze altijd richten op waar je nu bent.",
		"fact": "In de warme vallei van Mogán groeien papaja's, mango's en avocado's.",
		"ask": "Hoe heet Puerto de Mogán ook wel?", "options": ["Klein Venetië", "Klein Parijs", "Klein Brugge"], "good": 0},
	"La Aldea": {
		"tip": "Hierna komt de drakenkust. Koop raketten: een draak heeft veel kracht, maar vliegt recht op je af als hij vuur spuwt.",
		"fact": "Op 11 september vieren ze hier de Fiesta del Charco. Iedereen springt dan met kleren aan in de lagune.",
		"ask": "Wanneer kregen de boeren van La Aldea eindelijk hun land?", "options": ["1483", "1777", "1927"], "good": 2},
	"Agaete": {
		"tip": "Meerdere beesten snel na elkaar verslaan geeft een reeks. Bij een lange reeks tellen je punten tot drie keer.",
		"fact": "In de vallei van Agaete groeit koffie. Dat is heel bijzonder, want bijna nergens anders in Europa kan dat.",
		"ask": "Wat groeit er in de vallei van Agaete, bijna uniek in Europa?", "options": ["Koffie", "Rijst", "Vanille"], "good": 0},
	"Guía": {
		"tip": "Rijd je alleen met koplampen, dan zie je rode ogen van ver. Dat zijn tibicenas. Rijd ze omver voor ze springen.",
		"fact": "Guía is bekend om zijn queso de flor. Voor die kaas gebruiken ze het sap van distelbloemen om de melk te laten stremmen.",
		"ask": "Welke plant gebruiken ze voor de kaas van Guía?", "options": ["Lavendel", "Distelbloem", "Cactus"], "good": 1},
	"Bañaderos": {
		"tip": "Dit is de laatste pomp voor Las Palmas. Maak alles op in de garage, want op het plein wacht de zwaarste strijd.",
		"fact": "De noordkust is vochtiger en groener dan het zuiden. Daarom zie je hier zoveel bananenplantages.",
		"ask": "Waarom groeien bananen vooral in het noorden van het eiland?", "options": ["Daar is het vochtiger", "Daar is het kouder", "Daar ligt meer zand"], "good": 0},
	"San Bartolomé": {
		"tip": "In de bergen verbruik je meer benzine. Laat de camper bergaf rollen om te sparen.",
		"fact": "De oude naam van dit bergdorp is Tunte. Zo noemden de oude Canariërs het al.",
		"ask": "Wat is de oude naam van San Bartolomé?", "options": ["Gando", "Tunte", "Ansite"], "good": 1},
	"Tejeda": {
		"tip": "Roque Nublo is het zwaarste gevecht van het binnenland. Ga er pas heen met een sterk schild.",
		"fact": "Rond februari bloeien hier duizenden amandelbomen. Het dorp viert dat met een feest en met marsepein.",
		"ask": "Welke bomen bloeien rond februari in Tejeda?", "options": ["Kersenbomen", "Amandelbomen", "Olijfbomen"], "good": 1},
}

const SHOP := [
	["geweer", "Geweer", "Meer schade en sneller schieten te voet", 100],
	["dakkanon", "Dakkanon", "Meer schade en minder snel oververhit", 150],
	["raket", "Raketten", "Zware ontploffing, elk niveau sneller herladen", 250],
	["schild", "Energieschild", "Vangt schade op en laadt vanzelf op", 200],
	["pantser", "Pantserplaten", "Meer kracht, je ziet de platen op de camper", 150],
	["ram", "Ramkoevanger", "Beesten overrijden doet meer pijn", 120],
	["motor", "Motor", "Sneller optrekken en hogere snelheid", 140],
	["tank", "Benzinetank", "Verder rijden met één tankbeurt", 90],
]
const MAX_LEVEL := 5


static func cost(key: String, level: int) -> int:
	for s: Array in SHOP:
		if s[0] == key:
			return int(round(s[3] * [1.0, 1.8, 3.0, 4.5, 6.5][mini(level, 4)] / 10.0) * 10.0)
	return 0
