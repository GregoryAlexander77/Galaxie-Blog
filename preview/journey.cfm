<!--- A journey: a road trip that plays in a post's hero (2026-12-25). Included by preview/maps.cfm, which already checked the map and
read the journey (models/services/Journeys.cfc). The page shows its cover, its title and a Play button; assets/js/galaxieJourney.js loads
the map when Play is pressed. full=1 opens it on its own, for browsers that can't make a frame full screen (iPhone). --->
<cfsilent>
<cfscript>
	journeyWords = {};
	for (journeyWord in listToArray("play,pause,again,previous,next,seek,loading,retry,speed,slow,normal,fast,full,close,mile,km,miles,kms,theEnd,scenic,photo,photoStop,poi,lodging,gas,food,from,to,detour,add,takeOut,inTrip,extra,minutes,hours,closeCard,alternate,take,mainRoad,instead,credits,madeWith,feet,meters,climb,highest,traffic1,traffic2,traffic3,traffic4,traffic5,weather,skyNow,clear,part,cloud,rain,snow,storm,fog,wind")) {
		journeyWords[journeyWord] = application.blog.t("journey." & journeyWord);
	}
	journeyCover = application.blog.journeys.stillOf(journey);
	journeyFull = (URL.full ?: "") eq "1";
	// The Journey window's picture for the post cards: the player in a frame nobody sees, and how many dots the picture has for each of its own.
	journeyPicture = (URL.picture ?: "") eq "1" ? 3 : 0;
	journeyFolder = application.baseUrl & "/assets";
	journeyFileVersion = function (required string file) {
		return dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/" & arguments.file)).lastModified, "yyyymmddHHnnss");
	};
	journeyPage = {
		"journey": journey,
		"words": journeyWords,
		"files": {
			"js": journeyFolder & "/libs/maplibre/maplibre-gl.js?v=5.24.0",
			"css": journeyFolder & "/libs/maplibre/maplibre-gl.css?v=5.24.0"
		},
		"full": journeyFull,
		"picture": journeyPicture,
		// The weather at one of its stops (2026-12-26): the stop goes after it.
		"weatherUrl": application.baseUrl & "/api/weather.cfm?" & (structKeyExists(URL, "journeyDraft") ? "journeyDraft=1&n=" & dateTimeFormat(now(), "HHnnss") : "mapId=" & val(URL.mapId)),
		"fullUrl": application.baseUrl & "/preview/maps.cfm?" & (structKeyExists(URL, "journeyDraft") ? "journeyDraft=1" : "mapId=" & val(URL.mapId) & "&mapType=route") & "&full=1"
	};
</cfscript>
</cfsilent><!DOCTYPE html>
<cfoutput><html lang="#encodeForHtmlAttribute(application.blog.getPageLanguage())#">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<title>#encodeForHtml(len(journey.title) ? journey.title : application.blog.t("journey.label"))#</title>
	<link rel="stylesheet" href="#journeyFolder#/css/galaxieStops.css?v=#journeyFileVersion('css/galaxieStops.css')#">
	<link rel="stylesheet" href="#journeyFolder#/css/galaxieJourney.css?v=#journeyFileVersion('css/galaxieJourney.css')#">
</head>
<body>
<div id="gj" role="region" aria-label="#encodeForHtmlAttribute(len(journey.title) ? journey.title : application.blog.t('journey.label'))#">
	<div id="gj-map"></div>
	<div id="gj-still"><cfif len(journeyCover)><img src="#encodeForHtmlAttribute(journeyCover)#" alt=""></cfif>
		<div id="gj-lead">
			<cfif len(journey.title)><h2>#encodeForHtml(journey.title)#</h2></cfif>
			<p>#encodeForHtml(journey.subtitle)#<cfif len(journey.subtitle)> · </cfif><span id="gj-miles"></span></p>
			<button type="button" id="gj-go"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 4.500v15l12.500-7.500z"/></svg><span>#encodeForHtml(journeyWords.play)#</span></button>
		</div>
	</div>
	<div id="gj-pic"></div>
	<div id="gj-bar">
		<p id="gj-cap" aria-live="off"></p>
		<button type="button" class="gj-b" id="gj-speed"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4.500 18a9 9 0 1 1 15 0M12 14l4-5"/></svg><span></span></button>
		<div id="gj-steps">
			<button type="button" class="gj-b" id="gj-prev"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 5h2.500v14H6zM19 5v14L9 12z"/></svg></button>
			<button type="button" class="gj-b" id="gj-pp"></button>
			<button type="button" class="gj-b" id="gj-next"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15.500 5H18v14h-2.500zM5 5v14l10-7z"/></svg></button>
		</div>
		<div id="gj-track" role="slider" tabindex="0" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><span id="gj-high" hidden></span><i id="gj-line"></i><b id="gj-knob"></b></div>
		<button type="button" id="gj-info" aria-expanded="true" aria-controls="gj-src"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9.500"/><path d="M12 11v6M12 7.200v.1"/></svg></button>
		<p id="gj-src"></p>
	</div>
	<nav id="gj-stops" aria-label="#encodeForHtmlAttribute(application.blog.t('journey.stops'))#"></nav>
	<button type="button" class="gj-b" id="gj-sky" hidden><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9 3.200v1.600M3.200 9h1.600M4.900 4.900l1.100 1.100M13.100 4.900L12 6M5.700 11.300a4 4 0 1 1 7-3.700M8.500 20h8.700a3.800 3.800 0 0 0 .4-7.600 5.300 5.300 0 0 0-10.200 1.200A3.250 3.250 0 0 0 8.500 20z"/></svg></button>
	<button type="button" class="gj-b" id="gj-full"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5"/></svg></button>
</div>
<script>window.galaxieJourney = #replace(serializeJSON(journeyPage), "</", "<\/", "all")#;</script>
<script src="#journeyFolder#/js/galaxieStops.js?v=#journeyFileVersion('js/galaxieStops.js')#"></script>
<script src="#journeyFolder#/js/galaxieJourney.js?v=#journeyFileVersion('js/galaxieJourney.js')#"></script>
<cfif journeyPicture><style>*, *::before, *::after { transition: none !important; animation: none !important; } ##gj-cap { display: none; }</style>
<script src="#journeyFolder#/js/galaxieJourneyPicture.js?v=#journeyFileVersion('js/galaxieJourneyPicture.js')#"></script>
</cfif></body>
</html></cfoutput>
