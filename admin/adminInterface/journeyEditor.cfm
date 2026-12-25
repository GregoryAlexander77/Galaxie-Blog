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
		"hasSearch": len(application.azureMapsApiKey ?: "") gt 0,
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
	#journeyEditor { padding: 4px 8px; }
	#jeTabs { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 12px; }
	.jeTwo { display: grid; grid-template-columns: minmax(320px, 5fr) minmax(0, 7fr); gap: 14px; align-items: start; }
	@media (max-width: 900px) { .jeTwo { grid-template-columns: 1fr; } }
	#jeMap { height: 520px; border-radius: 6px; overflow: hidden; position: relative; }
	#jeStops { list-style: none; margin: 10px 0 0; padding: 0; max-height: 470px; overflow-y: auto; }
	.jeStop { border: 1px solid rgba(128,128,128,.4); border-radius: 6px; padding: 8px; margin-bottom: 8px; }
	.jeHead { display: flex; align-items: center; gap: 6px; }
	.jeHead .k-textbox { flex: 1; min-width: 0; }
	.jeHead .k-button { flex: none; }
	.jeNumber { flex: none; width: 24px; height: 24px; line-height: 24px; border-radius: 50%; text-align: center; font-size: 12px; font-weight: 700; background: #23352c; color: #fff; }
	.jeVia .jeNumber { background: #fff; color: #23352c; box-shadow: inset 0 0 0 3px #23352c; }
	.jeRow { margin: 8px 0 0 30px; display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
	.jePictures { margin: 8px 0 0 30px; display: grid; gap: 6px; }
	.jePicture { display: grid; grid-template-columns: 76px minmax(0, 1fr) auto; gap: 8px; align-items: center; }
	.jePicture img { width: 76px; height: 52px; object-fit: cover; border-radius: 4px; }
	.jePicture .k-textbox { width: 100%; margin-bottom: 3px; }
	.jeSmall { white-space: nowrap; }
	#jeSearchBox { display: flex; gap: 6px; }
	#jeSearch { flex: 1; min-width: 0; }
	#jeFound { margin: 4px 0 0; padding: 0; list-style: none; }
	#jeFound button { display: block; width: 100%; text-align: left; margin-bottom: 3px; white-space: normal; height: auto; }
	#jeStatus { min-height: 22px; margin: 8px 0; }
	.jePin { width: 26px; height: 26px; box-sizing: border-box; line-height: 20px; border-radius: 50%; border: 3px solid #fff; background: #23352c; color: #fff; text-align: center; font: 700 12px/20px sans-serif; box-shadow: 0 2px 6px rgba(0,0,0,.5); cursor: grab; }
	.jePin.via { width: 18px; height: 18px; background: #fff; border-color: #23352c; }
	.jeAsk { display: grid; gap: 6px; color: #222; }
	.jeFrame { width: 854px; max-width: 100%; height: 564px; border: 0; display: block; margin: 0 auto; border-radius: 4px; }
	.jeFrame.phone { width: 340px; height: 350px; }
	.jeThumb { width: 120px; height: 74px; object-fit: cover; border-radius: 4px; vertical-align: middle; margin-right: 8px; }
	.jeFoot { display: flex; gap: 8px; align-items: center; margin-top: 10px; }
	#journeyEditor .k-button .fontAwesomeIcon { margin-right: 6px; }
	#journeyEditor .jeHead .k-button .fontAwesomeIcon { margin-right: 0; }
</style>

<cfoutput>
<div id="journeyEditor">
	<div id="jeTabs" role="tablist">
		<button type="button" class="k-button k-primary jeTab" role="tab" aria-selected="true" data-view="route">Route and pictures</button>
		<button type="button" class="k-button jeTab" role="tab" aria-selected="false" data-view="options">Options</button>
		<button type="button" class="k-button jeTab" role="tab" aria-selected="false" data-view="preview">Preview</button>
	</div>
	<div class="jeView" id="jeView-route">
		<div class="jeTwo">
			<div>
				<div id="jeSearchBox">
					<input type="text" id="jeSearch" class="k-textbox" placeholder="Find a place, for example Bryce Canyon" aria-label="Find a place to add">
					<button type="button" class="k-button" id="jeFind">Find</button>
				</div>
				<ul id="jeFound"></ul>
				<div class="k-form-hint" id="jeHint">Add the places in the order you drove them. You can also click the map to add a stop, or to make the road go a certain way, and drag a pin to move it.</div>
				<ol id="jeStops"></ol>
			</div>
			<div><div id="jeMap"></div></div>
		</div>
	</div>
	<div class="jeView" id="jeView-options" style="display: none;">
		<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
			<colgroup><col style="width: 24%"><col></colgroup>
			<cfset journeyRowsOut = [
				[ "Words" ],
				[ "Title:", '<input type="text" id="jeTitle" class="k-textbox" maxlength="120" style="width: 95%;">', "Shown over the cover, before the reader presses Play." ],
				[ "Second line:", '<input type="text" id="jeSubtitle" class="k-textbox" maxlength="200" style="width: 95%;" placeholder="Optional, for example From Panguitch to Capitol Reef">', "The length of the trip is added after it." ],
				[ "Distances in:", '<select id="jeUnits"><option value="mi">Miles</option><option value="km">Kilometers</option></select>', "" ],
				[ "Cover" ],
				[ "Cover picture:", '<span id="jeCoverPick"></span>', "Shown until the reader presses Play, and on your post cards. Without one, the first picture of the trip is used." ],
				[ "The drive" ],
				[ "Speed:", '<select id="jeSpeed"><option value="slow">Slow</option><option value="normal">Normal</option><option value="fast">Fast</option></select>', "The speed it starts with. Readers can change it while it plays." ],
				[ "Pace:", '<select id="jePace"><option value="steady">One steady speed</option><option value="interest">Faster through quiet stretches</option></select>', "Faster through quiet stretches goes by the scenic scores you give." ],
				[ "Camera:", '<select id="jeDistance"><option value="closer">Closer</option><option value="normal">Normal</option><option value="wider">Farther away</option></select>', "" ],
				[ "Map:", '<select id="jeMapKind"><option value="satellite">Satellite pictures</option><option value="map">Street map</option></select>', "The satellite pictures cover the United States only. Choose the street map for other countries." ],
				[ "Follow:", '<select id="jeFollow"><option value="road">The roads</option><option value="straight">Straight lines</option></select>', "Straight lines are for a hike, a train or a flight, or where there is no road." ],
				[ "Line color:", '<input type="color" id="jeLineColor" value="##ff7a1a">', "" ],
				[ "Pictures" ],
				[ "On computers:", '<select id="jePhotos"><option value="card">In a card, with the map around it</option><option value="fill">Over the whole hero</option></select>', "" ],
				[ "On phones:", '<select id="jePhotosPhone"><option value="fill">Over the whole hero</option><option value="card">In a card, with the map under it</option></select>', "" ],
				[ "Show each one for:", '<select id="jePhotoSeconds"><option value="3">3 seconds</option><option value="4">4 seconds</option><option value="5">5 seconds</option><option value="6">6 seconds</option><option value="8">8 seconds</option></select>', "" ],
				[ "The end" ],
				[ "Last stop:", '<select id="jeEnd"><option value="circle">A circle</option><option value="flag">A flag</option><option value="star">A star</option><option value="camera">A camera</option><option value="heart">A heart</option><option value="picture">A small round picture</option></select>', "The mark on the map where the trip ends. The map moves in on it when the drive is over." ],
				[ "Round picture:", '<span id="jeEndPick"></span>', "Without one, the last stop's first picture is used." ],
				[ "Scenic scores" ],
				[ "Show scores:", '<input type="checkbox" id="jeShowScore" class="k-checkbox"> <label for="jeShowScore" class="k-checkbox-label">Color the road by how scenic each stretch is, and show its score</label>', "Give each stop a score from 1 to 10 for the road that leads to it, under Route and pictures." ]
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
		<div class="jeFoot" style="margin: 0 0 10px;">
			<button type="button" class="k-button k-primary" id="jeAsComputer">As on a computer</button>
			<button type="button" class="k-button" id="jeAsPhone">As on a phone</button>
		</div>
		<div id="jePreview"></div>
	</div>
	<div id="jeStatus" role="status"></div>
	<div class="jeFoot">
		<button type="button" class="k-button k-primary" id="jeSave">Save journey</button>
		<span class="k-form-hint">It takes the place of the hero this #heroOwner.noun# has now.</span>
	</div>
	<input type="file" id="jeFiles" accept="image/*" multiple style="display: none;" aria-hidden="true" tabindex="-1">
</div>

#application.blog.mapRequests.scriptTag()#
<link rel="stylesheet" href="#application.baseUrl#/assets/libs/maplibre/maplibre-gl.css?v=5.24.0">
<script>window.galaxieJourneySettings = #replace(serializeJSON(journeySettings), "</", "<\/", "all")#;</script>
<script src="#application.baseUrl#/assets/libs/maplibre/maplibre-gl.js?v=5.24.0"></script>
<script src="#application.baseUrl#/assets/js/galaxieJourneyEditor.js?v=#journeyVersion('js/galaxieJourneyEditor.js')#"></script>
</cfoutput>
