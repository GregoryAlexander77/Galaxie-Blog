	<!---<cfdump var="#URL#">--->
	<cfscript>
		// Get the accent color of the selected theme. We will use this to color the map to match the theme.
		accentColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:'default',setting:'accentColor');
		// Instantiate the Render.cfc. This will be used to build the HTML for the image if the MediaUrl is present in the database.
		RendererObj = createObject("component", application.rendererComponentPath);
		// Same Page-Collection-vs-Post switch as enclosureImageEditor.cfm - see its comment.
		isPageCollectionEnclosure = (isDefined("URL.entityType") and URL.entityType eq 'pageCollection');
		// From the Scene editor (2026-10-21, owner): createAdminInterfaceWindow(19 or 20, mapId or 0, 'scene'). The map isn't any
		// post's: it is saved on its own and handed back to the Scene editor (window.galaxieSceneMapSaved), which places it in the scene.
		isSceneMap = isDefined("URL.otherArgs") and URL.otherArgs eq "scene";
		if (isSceneMap) {
			getPost = [{ "EnclosureMapId": val(URL.optArgs) gt 0 ? val(URL.optArgs) : "" }];
		} else if (isPageCollectionEnclosure) {
			getPost = application.blog.pageCollections.getPageCollectionByPageCollectionId(URL.optArgs);
		} else {
			// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
			getPost = application.blog.posts.getPostByPostId(URL.optArgs,true,true);
		}
		// cfdump var="#getPost#"
		// Only a hero and a scene's map are changed in place. A route put in the post's text is always a new one (2026-12-25): it used to take
		// the hero's map with it, so a post with a route or a journey as its hero lost that when a second route went into its text.
		isHeroRoute = (URL.otherArgs ?: "") eq "enclosureEditor";
		enclosureMapId = (isHeroRoute or isSceneMap) ? getPost[1]["EnclosureMapId"] : "";
		mapRouteId = 0;
		// The stops there are, in their order, so they can be changed (2026-12-25; the form used to start empty). A map without a route has none.
		routeStops = [];
		if (len(enclosureMapId)) {
			for (routeRow in application.blog.media.getMapRoutesByMapId(enclosureMapId)) {
				arrayAppend(routeStops, { "id": val(routeRow["MapRouteId"]), "name": toString(routeRow["Location"]), "lat": val(listFirst(routeRow["GeoCoordinates"])), "lon": val(listLast(routeRow["GeoCoordinates"])) });
			}
			if (arrayLen(routeStops)) {
				mapRouteId = routeStops[1].id;
			}
			// What each stop is, and its place card (2026-12-26).
			routeDetails = application.blog.journeys.getStops(enclosureMapId);
			for (i = 1; i lte arrayLen(routeDetails); i++) {
				structAppend(routeStops[i], routeDetails[i], true);
			}
		}
		routeStopsJson = replace(serializeJSON(routeStops), "</", "<\/", "all");
	</cfscript>
		
	<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
	<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
	<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
	<!-- The blog asks Azure Maps, so its key isn't in the page. -->
	<cfoutput>#application.blog.mapRequests.scriptTag()#</cfoutput>
	

	<cfset placeSearch = { "id": "route", "label": "Add a place" }>
	<div class="gpWindow" id="routeEditor">
		<div class="gpTwo">
			<div>
				<cfinclude template="placeSearch.cfm">
				<div class="gpField">
					<label for="routeTravelMode">Travel by</label>
					<select id="routeTravelMode">
						<option value="bicycle">Bicycle</option>
						<option value="bus">Bus</option>
						<option value="car" selected>Car</option>
						<option value="motorcycle">Motorcycle</option>
						<option value="pedestrian">On foot</option>
					</select>
				</div>
				<div class="k-form-hint">Add the places in the order you drove them. Drag a stop by its handle to change the order. You can also click the map to add a stop, and drag a pin to move it.</div>
				<div class="gpScroll"><ol class="gpStops" id="routeStops"></ol></div>
			</div>
			<div><div class="gpMap" id="routeMap"></div></div>
		</div>
		<div class="gpStatus" id="routeStatus" role="status"></div>
		<div class="gpFoot">
			<button type="button" class="k-button k-primary" id="routeSave">Save map routes</button>
			<span class="k-form-hint"><cfif isSceneMap>It goes into the scene.<cfelseif URL.otherArgs eq "enclosureEditor">It takes the place of the hero this <cfif isPageCollectionEnclosure>collection<cfelse>post</cfif> has now.<cfelse>It goes into the text, where the cursor is.</cfif></span>
		</div>
	</div>

	<script>
	(function () {
		var stops = <cfoutput>#routeStopsJson#</cfoutput>;
		<!--- The blog asks Azure for the road between 31 stops at the most (MapRequests.cfc). --->
		var MOST = 31;
		var map = null, points = null, ready = false, edited = false, asking = 0;
		var travelMode = $("#routeTravelMode").kendoDropDownList({ change: function () { draw(); } }).data("kendoDropDownList");

		function status(text) { $("#routeStatus").text(text || ""); }
		<!--- A stop's name is kept in a list with these two signs between its parts (getWaypoints). --->
		function nameOf(stop, i) { return $.trim(String(stop.name || "").replace(/[:_]+/g, " ")) || "Stop " + (i + 1); }

		var list = galaxiePlaces.stops($("#routeStops"), {
			points: function () { return stops; },
			changed: function () { edited = true; },
			moved: function () { changed(); },
			remove: function (i) { stops.splice(i, 1); changed(); }
		});
		function add(place, at) {
			if (stops.length >= MOST) { status("A route can have " + MOST + " stops at the most."); return false; }
			stops.splice(at === undefined ? stops.length : at, 0, place);
			changed();
			return true;
		}
		galaxiePlaces.search({
			id: "route", say: status,
			near: function () { return stops[stops.length - 1]; },
			take: function (place) {
				if (add({ name: place.typed ? "" : place.name, lat: place.lat, lon: place.lon, bounds: place.bounds, kind: place.kind, services: place.services }) && ready) { galaxiePlaces.azureFit(map, stops); }
				$("#routeSearch").trigger("focus");
			}
		});
		function changed() { edited = true; list.draw(); draw(); }
		var shut = galaxiePlaces.window($("#routeEditor"), {
			title: "Map Routes", lost: "The changes to this route are lost.",
			changed: function () { return edited; },
			close: function () { edited = false; asking++; if (map) { galaxiePlaces.azureClose(map); map = null; ready = false; } }
		});

		<!--- ---------- the map ---------- --->

		function draw() {
			var mine = ++asking;
			if (!ready) { return; }
			galaxiePlaces.azurePins(map, stops, changed, true);
			if (stops.length < 2) { points.clear(); status(stops.length ? "Add the next place." : ""); return; }
			status("Finding the road\u2026");
			galaxieMaps.route({ query: stops.map(function (stop) { return stop.lat + "," + stop.lon; }).join(":"), travelMode: travelMode.value() }).then(function (directions) {
				var road = [], found = directions.routes[0], meters = (found.summary || {}).lengthInMeters;
				<!--- The stops changed while Azure looked: a newer answer is on its way. --->
				if (mine !== asking) { return; }
				found.legs.forEach(function (leg) { leg.points.forEach(function (at) { road.push([at.longitude, at.latitude]); }); });
				points.clear();
				points.add(new atlas.data.LineString(road));
				status(!meters ? "" : galaxiePlaces.units() === "km" ? Math.round(meters / 1000) + " km" : Math.round(meters / 160.9344) / 10 + " miles");
			}).catch(function (error) {
				console.log("Error loading the route: " + error);
				if (mine === asking) { points.clear(); status("No road was found between these places."); }
			});
		}
		<!--- One map for the whole window, so the style chosen with its buttons stays when a stop is added or moved. --->
		function start() {
			galaxiePlaces.azureMap("routeMap", { center: [-98, 39], zoom: 3, style: "road_shaded_relief" }, ["road", "road_shaded_relief", "satellite", "satellite_road_labels"], function (made, source) {
				map = made; points = source;
				made.layers.add(new atlas.layer.LineLayer(points, null, { strokeColor: "#<cfoutput>#accentColor#</cfoutput>", strokeWidth: 5, lineJoin: "round", lineCap: "round" }), "labels");
				galaxiePlaces.azureAsk(made, function () {
					var here = [["Add a stop here", function (lat, lon) { if (add({ name: "", lat: lat, lon: lon })) { $("#routeStops input").last().trigger("focus"); } }]];
					if (stops.length > 1) { here.push(["Add a stop along the way", function (lat, lon) { var p = { name: "", lat: lat, lon: lon }; add(p, galaxiePlaces.bestPlace(stops, p)); }]); }
					return here;
				});
				ready = true;
				galaxiePlaces.azureFit(map, stops);
				draw();
			});
		}

		<!--- ---------- saving ---------- --->

		<!--- name_latitude_longitude for every stop, with a colon between them: Media.cfc saveMapRoute takes the list apart. --->
		function getWaypoints() {
			return stops.map(function (stop, i) { return nameOf(stop, i) + "_" + stop.lat + "_" + stop.lon; }).join(":");
		}

		$("#routeSave").on("click", function () {
			if (stops.length < 2 || !ready) {
				status(stops.length < 2 ? "Add at least two places first." : "The map is still loading. Please try again in a moment.");
				return;
			}

			<!--- Get the selected zoom and map style from the map --->
			let mapZoom = map.getCamera().zoom;
			let mapStyle = map.getStyle().style;

			<!--- Let the user know that we are processing the data --->
			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we create your map.", icon: "k-ext-information" }));

			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Media.cfc?method=saveMapRoute&csrfToken=<cfoutput>#csrfToken#</cfoutput>',
				data: {
					provider: 'Azure Maps',
					locationGeoCoordinates: getWaypoints(),
					stops: JSON.stringify(stops.map(function (stop) { return { lat: stop.lat, lon: stop.lon, kind: stop.kind || "stop", services: stop.services || [], card: stop.card || {} }; })),
					<!--- Is this an enclosure? The otherArgs in the URL will determine what tinymce editor instance is being used. --->
					isEnclosure: <cfif URL.otherArgs eq 'enclosureEditor'>true<cfelse>false</cfif>,
					mapId: "<cfoutput>#enclosureMapId#</cfoutput>",
					mapRouteId: "<cfoutput>#mapRouteId#</cfoutput>",
					<cfif isSceneMap>
					postId: "",
					<cfelseif isPageCollectionEnclosure>
					pageCollectionId: "<cfoutput>#URL.optArgs#</cfoutput>",
					<cfelse>
					postId: "<cfoutput>#URL.optArgs#</cfoutput>",
					</cfif>
					mapZoom: mapZoom,
					mapType: mapStyle
				},
				dataType: "json",
				success: saveMapRouteResponse, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {

				<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveMapRoute function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					<!--- Do nothing --->
				});		
			});
		});

		function saveMapRouteResponse(response){
			<cfif isSceneMap>
			<!--- A scene's route map: back to the Scene editor, which places it. --->
			kendo.ui.ExtWaitDialog.hide();
			try { window.galaxieSceneMapSaved({ mapId: JSON.parse(response.mapId), routes: true, title: nameOf(stops[0], 0) }); } catch (e) {}
			shut();
			return;
			</cfif>

			<!--- alert(JSON.parse(response.postId)); --->
			var postId = parseInt(response.postId, 10) || 0;
			var mapId = JSON.parse(response.mapId);

			<!--- Create our iframe html string --->
			var mapIframeHtml = '<iframe data-type="map" data-id=' + mapId + ' src="<cfoutput>#application.baseUrl#</cfoutput>/preview/maps.cfm?mapId=' + mapId + '&mapType=route" width="768" height="432" allowfullscreen="allowfullscreen"></iframe>';
			<!--- Insert the HTML string into the active editor If this is the enclosure content, replace the content. If it is a post editor, insert the content --->
			tinymce.activeEditor.<cfif URL.otherArgs eq 'enclosureEditor'>setContent<cfelse>insertContent</cfif>(mapIframeHtml);
			<!--- A Page Collection's hero has the same editor as a post's since 2026-12-09; its Page Collection Detail window and the grid
			behind it are refreshed too (window.currentEnclosureEntityType is set by enclosureImageEditor.cfm). --->
			if (window.currentEnclosureEntityType === 'pageCollection') {
				try { reloadPageCollectionHeroPreview(<cfoutput>#val(URL.optArgs)#</cfoutput>); } catch(e) {}
				try { $("#configurePageCollectionsWindow").data("kendoWindow").refresh(); } catch(e) {}
			}

			<!--- Use a quick set timeout in order for the data to load. --->
			setTimeout(function() {
				<!--- Close the wait window that was launched in the calling function. --->
				kendo.ui.ExtWaitDialog.hide();
				<!--- Refresh the thumbnail image on the post detail page --->
				if (postId) { reloadEnclosureThumbnailPreview(postId); }
				<!--- Close the window --->
				shut();
			}, 500);

		}

		list.draw();
		start();
	})();
	</script>
