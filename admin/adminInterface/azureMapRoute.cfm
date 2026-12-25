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
		}
		routeStopsJson = replace(serializeJSON(routeStops), "</", "<\/", "all");
	</cfscript>
		
	<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
	<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
	<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
	<!-- The blog asks Azure Maps, so its key isn't in the page. -->
	<cfoutput>#application.blog.mapRequests.scriptTag()#</cfoutput>
	

	<cfset placeSearch = { "id": "route", "label": "Add a place" }>
	<div class="gpTwo gpFull" id="routeEditor">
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
			<div class="k-form-hint">Add the places in the order you drove them. Drag a stop by its handle to change the order.</div>
			<ol class="gpStops" id="routeStops"></ol>
			<div class="gpStatus" id="routeStatus" role="status"></div>
			<button type="button" class="k-button k-primary" id="routeSave">Save map</button>
		</div>
		<div><div class="gpMap" id="routeMap"></div></div>
	</div>

	<script>
	(function () {
		var stops = <cfoutput>#routeStopsJson#</cfoutput>;
		<!--- The blog asks Azure for the road between 31 stops at the most (MapRequests.cfc). --->
		var MOST = 31;
		var map = null, points = null, ready = false, starting = false, asking = 0;
		var travelMode = $("#routeTravelMode").kendoDropDownList({ change: function () { draw(); } }).data("kendoDropDownList");

		function status(text) { $("#routeStatus").text(text || ""); }
		<!--- A stop's name is kept in a list with these two signs between its parts (getWaypoints). --->
		function nameOf(stop, i) { return $.trim(String(stop.name || "").replace(/[:_]+/g, " ")) || "Stop " + (i + 1); }

		var list = galaxiePlaces.stops($("#routeStops"), {
			points: function () { return stops; },
			<!--- Typing a name changes its pin only. --->
			changed: function () { drawPins(); },
			moved: function () { changed(); },
			remove: function (i) { stops.splice(i, 1); changed(); }
		});
		galaxiePlaces.search({
			id: "route", say: status,
			near: function () { return stops[stops.length - 1]; },
			take: function (place) {
				if (stops.length >= MOST) { status("A route can have " + MOST + " stops at the most."); return; }
				stops.push({ name: place.typed ? "" : place.name, lat: place.lat, lon: place.lon, bounds: place.bounds });
				changed();
				$("#routeSearch").trigger("focus");
			}
		});
		function changed() { list.draw(); draw(); }

		<!--- ---------- the map ---------- --->

		var road = null;
		function drawPins() {
			if (!ready) { return; }
			points.clear();
			points.add(stops.map(function (stop, i) {
				<!--- The place the trip ends is red. --->
				return new atlas.data.Feature(new atlas.data.Point([Number(stop.lon), Number(stop.lat)]), { title: nameOf(stop, i), iconImage: i && i === stops.length - 1 ? "pin-red" : "pin-blue" });
			}));
			if (road) { points.add(new atlas.data.LineString(road)); }
		}
		function draw() {
			var mine = ++asking, only = stops[0];
			road = null;
			if (!starting) { start(); return; }
			if (!stops.length) { drawPins(); status(""); return; }
			if (!ready) { return; }
			drawPins();
			if (stops.length === 1) {
				map.setCamera(only.bounds ? { bounds: only.bounds, padding: 0 } : { center: [Number(only.lon), Number(only.lat)], zoom: 10 });
				status("Add the next place.");
				return;
			}
			map.setCamera({ bounds: atlas.data.BoundingBox.fromPositions(stops.map(function (stop) { return [Number(stop.lon), Number(stop.lat)]; })), padding: 100 });
			status("Finding the road\u2026");
			galaxieMaps.route({ query: stops.map(function (stop) { return stop.lat + "," + stop.lon; }).join(":"), travelMode: travelMode.value() }).then(function (directions) {
				<!--- The stops changed while Azure looked: a newer answer is on its way. --->
				if (mine !== asking) { return; }
				road = [];
				directions.routes[0].legs.forEach(function (leg) { leg.points.forEach(function (at) { road.push([at.longitude, at.latitude]); }); });
				drawPins();
				status("");
			}).catch(function (error) {
				console.log("Error loading the route: " + error);
				if (mine === asking) { status("No road was found between these places."); }
			});
		}
		<!--- One map for the whole window, so the style chosen with its buttons stays when a stop is added or moved. --->
		function start() {
			starting = true;
			galaxiePlaces.azureMap("routeMap", { center: [-98, 39], zoom: 3, style: "road_shaded_relief" }, ["road", "road_shaded_relief", "satellite", "satellite_road_labels"], function (made, source) {
				map = made; points = source;
				made.layers.add(new atlas.layer.LineLayer(points, null, { strokeColor: "#<cfoutput>#accentColor#</cfoutput>", strokeWidth: 5, lineJoin: "round", lineCap: "round" }), "labels");
				made.layers.add(new atlas.layer.SymbolLayer(points, null, {
					iconOptions: { image: ["get", "iconImage"], allowOverlap: true, ignorePlacement: true },
					textOptions: { textField: ["get", "title"], offset: [0, 1] },
					filter: ["any", ["==", ["geometry-type"], "Point"], ["==", ["geometry-type"], "MultiPoint"]]
				}));
				ready = true;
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
			$('#mapRoutingWindow').kendoWindow('destroy');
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
				$('#mapRoutingWindow').kendoWindow('destroy');
			}, 500);

		}

		changed();
	})();
	</script>
