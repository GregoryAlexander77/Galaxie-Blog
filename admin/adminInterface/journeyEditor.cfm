<!--- The Journey window (170, 2026-12-25, owner: "I want this on the hero where i can choose the route and the different options and
upload pictures myself"): the stops and their pictures, the options, and a preview that plays. Opened from the Hero window's toolbar
(enclosureImageEditor.cfm). optArgs is the postId, or a Page Collection's id with entityType pageCollection (heroOwner.cfm).
The window's script is assets/js/galaxieJourneyEditor.js; saving and the road are models/services/Journeys.cfc. --->
<cfinclude template="heroOwner.cfm">
<cfsilent>
<cfscript>
	journeyRow = arrayLen(heroRows) ? heroRows[1] : {};
	journeyMapId = val(journeyRow["EnclosureMapId"] ?: 0);
	journeyData = journeyMapId gt 0 ? application.blog.journeys.getJourney(journeyMapId) : {};
	journeyIsNew = structIsEmpty(journeyData);
	// A post that already shows a route map starts from its stops.
	journeyFromRoute = [];
	if (journeyIsNew and journeyMapId gt 0) {
		for (journeyRoute in application.blog.media.getMapRoutesByMapId(journeyMapId)) {
			arrayAppend(journeyFromRoute, { "id": val(journeyRoute["MapRouteId"]), "name": journeyRoute["Location"], "lat": val(journeyRoute["Latitude"]), "lon": val(journeyRoute["Longitude"]) });
		}
		arraySort(journeyFromRoute, function (a, b) { return sgn(a.id - b.id); });
		// What Map Routes knows about each stop comes along (2026-12-26).
		journeyDetails = application.blog.journeys.getStops(journeyMapId);
		for (i = 1; i lte arrayLen(journeyDetails); i++) {
			journeyFromRoute[i]["details"] = journeyDetails[i];
		}
	}
	journeyVersion = function (required string file) {
		return dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/" & arguments.file)).lastModified, "yyyymmddHHnnss");
	};
	journeySettings = {
		"base": application.baseUrl,
		"csrfToken": csrfToken,
		"owner": { "#heroOwner.idName#": heroOwner.id },
		"journey": journeyIsNew ? "" : journeyData,
		"fromRoute": journeyFromRoute,
		"title": journeyIsNew ? toString(heroOwnerIsPost ? (journeyRow["Title"] ?: "") : application.blog.heroes.loadEntity(heroOwner).getTitle()) : "",
		"alertWidth": application.kendoExtendedUiWindowWidth
	};
	blockClass = HtmlUtilsObj.getKendoClass("");
</cfscript>
</cfsilent>
<cfif not arrayLen(heroRows)>
	<p>This <cfoutput>#heroOwner.noun#</cfoutput> no longer exists.</p>
	<cfexit>
</cfif>

<style>
	#jeTabs { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 12px; }
	.jePictures { display: grid; gap: 10px; margin-bottom: 10px; }
	.jePicture { display: grid; grid-template-columns: 132px minmax(0, 1fr) auto; gap: 8px; align-items: center; }
	.jePicture img { width: 132px; height: 88px; object-fit: cover; border-radius: 4px; }
	.jePicture .k-textbox { width: 100%; margin-bottom: 3px; }
	.jeSign { padding: 3px 8px; border-radius: 5px; border: 2px solid #fff; background: #1c6b43; color: #fff; font: 700 12px/16px sans-serif; white-space: nowrap; box-shadow: 0 2px 6px rgba(0,0,0,.5); cursor: grab; }
	.jeSign svg { width: 12px; height: 12px; margin-left: 6px; vertical-align: -1px; fill: currentColor; }
	.jeFrom { width: 16px; height: 16px; box-sizing: border-box; border-radius: 50%; border: 4px solid #1c6b43; background: #fff; box-shadow: 0 1px 4px rgba(0,0,0,.5); cursor: grab; }
	#jeConnectors:empty, #jeDetours:empty, #jeAlternates:empty { display: none; }
	#jeAlternates .gpRow { margin-left: 0; }
	#jeAlternates .gpRow .k-textbox { flex: 1; min-width: 160px; }
	.jeWay { width: 18px; height: 18px; box-sizing: border-box; border-radius: 50%; border: 4px solid #7a2f8f; background: #fff; box-shadow: 0 1px 4px rgba(0,0,0,.5); cursor: grab; }
	.jeWay.through { width: 22px; height: 22px; background: #7a2f8f; border: 3px solid #fff; }
	.jeDetour { width: 30px; height: 30px; box-sizing: border-box; border-radius: 50%; border: 3px solid #fff; background: #0d4f6e; color: #fff; text-align: center; font-size: 13px; line-height: 24px; box-shadow: 0 2px 6px rgba(0,0,0,.5); cursor: grab; }
	.jeDetour i { margin: 0; }
	.jeFrom.side { border-color: #0d4f6e; }
	.jeExtra { font-size: .9em; opacity: .85; }
	#jeConnectors .gpRow { margin-left: 0; }
	#jeConnectors .gpRow .k-dropdown { width: 136px; margin-right: 6px; }
	.jeTogether { display: inline-flex; gap: 6px; }
	.jeWhat { flex: none; }
	.jeSign .gs-icon { width: auto; margin: 0 6px 0 0; }
	#jeConnectors .fa-diamond-turn-right { flex: none; width: 24px; text-align: center; }
	.jeFrame { width: 854px; max-width: 100%; height: 564px; border: 0; display: block; margin: 0 auto; border-radius: 4px; }
	.jeFrame.phone { width: 340px; height: 350px; }
	.jeParts { display: grid; grid-template-columns: minmax(0, 1fr) 190px; gap: 8px 14px; align-items: center; }
	.jeParts.two { grid-template-columns: minmax(0, 1fr) 190px 170px; }
	.jeParts b { font-weight: 600; }
	.jeHeights { margin-bottom: 18px; }
	.jeHeights svg { display: block; width: 100%; height: 90px; margin: 8px 0; }
	.jeHeights path { fill: currentColor; opacity: .35; }
	.jeNumbers { display: flex; flex-wrap: wrap; gap: 8px 22px; align-items: center; }
	.jeNumbers label { margin-right: 6px; }
	.jeNumbers .k-numerictextbox { width: 110px; }
	.jeDetail { display: inline-block; margin-right: 22px; }
	.jeDetailLinks { margin-top: 8px; }
	.jeDetailLinks a { margin-right: 18px; }
	@media (max-width: 600px) { .jeParts, .jeParts.two { grid-template-columns: 1fr 1fr; } .jeParts > .jePart { grid-column: 1 / -1; } .jeParts > .jeHead { display: none; } }
	.jeParts .k-dropdown { width: 100%; }
	.jeThumb { width: 120px; height: 74px; object-fit: cover; border-radius: 4px; vertical-align: middle; margin-right: 8px; }
</style>

<cfoutput>
<div id="journeyEditor" class="gpWindow">
	<div id="jeTabs" role="tablist">
		<button type="button" class="k-button k-primary jeTab" role="tab" aria-selected="true" data-view="route">Route and pictures</button>
		<button type="button" class="k-button jeTab" role="tab" aria-selected="false" data-view="options">Options</button>
		<button type="button" class="k-button jeTab" role="tab" aria-selected="false" data-view="preview">Preview</button>
	</div>
	<div class="jeView" id="jeView-route">
		<div class="gpTwo">
			<div>
				<cfset placeSearch = { "id": "je", "label": "Add a place" }>
				<cfinclude template="placeSearch.cfm">
				<div class="k-form-hint">Add the places in the order you drove them, or click the map.&nbsp; <a href="##" id="jeMore" role="button">What else can I do here?</a></div>
				<!--- Opened in a window of its own (2026-12-27, owner). Here it was four narrow columns: Kendo puts what is in a k-form-hint side by side. --->
				<ul id="jeHelp" style="display: none;">
					<li>Drag a stop by its handle to change the order, or drag its pin on the map to move it.</li>
					<li>Click the map to add a stop, or to make the road go a certain way.</li>
					<li>Click the road to add an <b>alternate route</b>, another road readers can take, or a <b>connector</b>, a short dotted line with a sign that points the way to another place. A connector can also start at a stop: click its pin. Beside the road, its sign stands where you clicked. It can have an icon, such as an airport, and a place card and pictures for readers who tap it.</li>
					<li>Tick <b>Optional detour</b> to take a stop off the road: readers can add it to the trip, or drive past.</li>
				</ul>
				<div class="gpScroll">
					<ol class="gpStops" id="jeStops"></ol>
					<ol class="gpStops" id="jeDetours" aria-label="Optional detours"></ol>
					<ol class="gpStops" id="jeAlternates" aria-label="Alternate routes"></ol>
					<ol class="gpStops" id="jeConnectors" aria-label="Connectors"></ol>
				</div>
			</div>
			<div><div class="gpMap" id="jeMap"></div></div>
		</div>
	</div>
	<div class="jeView" id="jeView-options" style="display: none;">
		<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
			<colgroup><col style="width: 24%"><col></colgroup>
			<!--- What readers see about the road (2026-12-26, owner): one line each, and the explanation in a window of its own. --->
			<cfsavecontent variable="journeyDetailBoxes"><cfloop array="#[ [ "jeShowScore", "Interest" ], [ "jeShowElevation", "Elevation" ], [ "jeShowTraffic", "Traffic" ], [ "jeShowWeather", "Weather" ] ]#" index="journeyDetail"><span class="jeDetail"><input type="checkbox" id="#journeyDetail[1]#" class="k-checkbox"><label for="#journeyDetail[1]#" class="k-checkbox-label">#journeyDetail[2]#</label></span></cfloop>
				<div class="jeDetailLinks"><a href="##" id="jeAboutDetails" role="button">What are these?</a><a href="##" id="jeEditDetails" role="button">Edit the road details</a></div></cfsavecontent>
			<cfset journeyRowsOut = [
				[ "Words" ],
				[ "Title:", '<input type="text" id="jeTitle" class="k-textbox" maxlength="120" style="width: 95%;">', "Shown over the cover, before the reader presses Play." ],
				[ "Second line:", '<input type="text" id="jeSubtitle" class="k-textbox" maxlength="200" style="width: 95%;" placeholder="Optional, for example From Panguitch to Capitol Reef">', "The length of the trip is added after it." ],
				[ "Distances in:", '<select id="jeUnits"><option value="mi">Miles</option><option value="km">Kilometers</option></select>', "" ],
				[ "Cover" ],
				[ "Cover picture:", '<span id="jeCoverPick"></span>', "Shown until the reader presses Play, on your post cards and when the post is shared. Without one, the cards and shared links show a picture of the map with the player's buttons, made each time you save, and the hero shows the first picture of the trip." ],
				[ "The drive" ],
				[ "Speed:", '<select id="jeSpeed"><option value="slow">Slow</option><option value="normal">Normal</option><option value="fast">Fast</option></select>', "The speed it starts with. Readers can change it while it plays." ],
				[ "Pace:", '<select id="jePace"><option value="steady">One steady speed</option><option value="interest">Faster through quiet stretches</option></select>', "Faster through quiet stretches goes by the interest scores you give, under Road details." ],
				[ "Camera:", '<select id="jeDistance"><option value="closer">Closer</option><option value="normal">Normal</option><option value="wider">Farther away</option></select>', "" ],
				[ "Map:", '<select id="jeMapKind"><option value="satellite">Satellite pictures</option><option value="map">Street map</option></select>', "The satellite pictures cover the United States only. Choose the street map for other countries." ],
				[ "Map credits:", '<select id="jeCredits"><option value="tucked">Tucked away</option><option value="shown">Always shown</option></select>', "Who made the map has to be named. Tucked away shows it for five seconds, then folds it into a small &##9432; button that opens it again." ],
				[ "Follow:", '<select id="jeFollow"><option value="road">The roads</option><option value="straight">Straight lines</option></select>', "Straight lines are for a hike, a train or a flight, or where there is no road." ],
				[ "Line color:", '<input type="color" id="jeLineColor" value="##ff7a1a">', "" ],
				[ "Pictures" ],
				[ "On computers:", '<select id="jePhotos"><option value="card">In a card, with the map around it</option><option value="fill">Over the whole hero</option></select>', "" ],
				[ "On phones:", '<select id="jePhotosPhone"><option value="fill">Over the whole hero</option><option value="card">In a card, with the map under it</option></select>', "" ],
				[ "Show each one for:", '<select id="jePhotoSeconds"><option value="3">3 seconds</option><option value="4">4 seconds</option><option value="5">5 seconds</option><option value="6">6 seconds</option><option value="8">8 seconds</option></select>', "" ],
				[ "The end" ],
				[ "Last stop:", '<select id="jeEnd"><option value="circle">A circle</option><option value="flag">A flag</option><option value="star">A star</option><option value="camera">A camera</option><option value="heart">A heart</option><option value="picture">A small round picture</option></select>', "The mark on the map where the trip ends. The map moves in on it when the drive is over." ],
				[ "Round picture:", '<span id="jeEndPick"></span>', "Without one, the last stop's first picture is used." ],
				[ "Road details" ],
				[ "Show readers:", journeyDetailBoxes, "" ]
			]>
			<cfloop array="#journeyRowsOut#" index="journeyLine">
				<cfif arrayLen(journeyLine) eq 1>
					<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
					<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">#journeyLine[1]#</h4></td></tr>
				<cfelse>
					<tr>
						<td class="#blockClass#" align="right" valign="top">#journeyLine[1]#</td>
						<td class="#blockClass#">#journeyLine[2]#<cfif len(journeyLine[3])><div class="k-form-hint">#journeyLine[3]#</div></cfif></td>
					</tr>
				</cfif>
				<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
			</cfloop>
		</table>
	</div>
	<div class="jeView" id="jeView-preview" style="display: none;">
		<div class="gpFoot" style="margin: 0 0 10px;">
			<button type="button" class="k-button k-primary" id="jeAsComputer">As on a computer</button>
			<button type="button" class="k-button" id="jeAsPhone">As on a phone</button>
		</div>
		<div id="jePreview"></div>
	</div>
	<div class="gpStatus" id="jeStatus" role="status"></div>
	<div class="gpFoot">
		<button type="button" class="k-button k-primary" id="jeSave">Save journey</button>
		<span class="k-form-hint">It takes the place of the hero this #heroOwner.noun# has now.</span>
	</div>
	<input type="file" id="jeFiles" accept="image/*" multiple style="display: none;" aria-hidden="true" tabindex="-1">
</div>

#application.blog.mapRequests.scriptTag()#
<link rel="stylesheet" href="#application.baseUrl#/assets/libs/maplibre/maplibre-gl.css?v=5.24.0">
<script>window.galaxieJourneySettings = #replace(serializeJSON(journeySettings), "</", "<\/", "all")#;</script>
<script src="#application.baseUrl#/assets/libs/maplibre/maplibre-gl.js?v=5.24.0"></script>
<script src="#application.baseUrl#/assets/js/galaxieElevation.js?v=#journeyVersion('js/galaxieElevation.js')#"></script>
<script src="#application.baseUrl#/assets/js/galaxieJourneyEditor.js?v=#journeyVersion('js/galaxieJourneyEditor.js')#"></script>
</cfoutput>
