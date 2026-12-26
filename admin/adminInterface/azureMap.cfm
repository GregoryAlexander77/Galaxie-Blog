	<!---<cfdump var="#URL#">--->
	<cfscript>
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
		// Get the mapId if already present.
		mapId = getPost[1]["EnclosureMapId"];
		// Get static map data
		if (isDefined("mapId") and len(mapId)) {
			getMap = application.blog.media.getMapByMapId(mapId);
		} else {
			getMap = [];
		}
		// cfdump var="#getMap#"
		if (arrayLen(getMap)) {
			// If the map exists, set the vars.
			geoCoordinates = getMap[1]["GeoCoordinates"];
			latitude = getMap[1]["Latitude"];
			longitude = getMap[1]["Longitude"];
			location = getMap[1]["Location"];
			mapType = getMap[1]["MapType"];
			zoom = getMap[1]["Zoom"];
			customMarkerUrl = getMap[1]["CustomMarkerUrl"];
			outlineMap = getMap[1]["OutlineMap"];
			hasMapRoutes = getMap[1]["HasMapRoutes"];
			// Optional vars
			topLeftPointLat = getMap[1]["TopLeftLatitude"];
			topLeftPointLon = getMap[1]["TopLeftLongitude"];
			btmRightPointLat = getMap[1]["BottomRightLatitude"];
			btmRightPointLon = getMap[1]["BottomRightLongitude"];
		} else {
			// If the map exists, set the vars.
			geoCoordinates = "";
			latitude = "";
			longitude = "";
			location = "";
			mapType = "";
			zoom = "";
			customMarkerUrl = "";
			outlineMap = false;
			hasMapRoutes = "";
			// Optional vars
			topLeftPointLat = "";
			topLeftPointLon = "";
			btmRightPointLat = "";
			btmRightPointLon = "";
		}
		// The map there is opens again (2026-12-25), as a hero's or a scene's. In the post's text a map is always a new one, and starts empty.
		mapStarts = { "name": "", "lat": 0, "lon": 0, "zoom": 10, "style": "" };
		if ((isSceneMap or (URL.otherArgs ?: "") eq "enclosureEditor") and isNumeric(latitude) and isNumeric(longitude) and not (isBoolean(hasMapRoutes) and hasMapRoutes)) {
			mapStarts = { "name": toString(location), "lat": val(latitude), "lon": val(longitude), "zoom": val(zoom) gt 0 ? val(zoom) : 10, "style": toString(mapType) };
		}
		mapStartsJson = replace(serializeJSON(mapStarts), "</", "<\/", "all");
	</cfscript>
		
	<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
	<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
	<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
	<!-- The blog asks Azure Maps, so its key isn't in the page. -->
	<cfoutput>#application.blog.mapRequests.scriptTag()#</cfoutput>

	<cfset placeSearch = { "id": "map", "value": mapStarts.name }>
	<div class="gpWindow" id="mapEditor">
		<div class="gpTwo">
			<div>
				<cfinclude template="placeSearch.cfm">
				<div class="k-form-hint">Pick a suggestion to put a pin on the map. You can also click the map to put the pin there, and drag it to move it. The buttons on the map change its style and zoom, and it is saved the way you see it.</div>
			</div>
			<div><div class="gpMap" id="mapMap"></div></div>
		</div>
		<div class="gpStatus" id="mapStatus" role="status"></div>
		<div class="gpFoot">
			<button type="button" class="k-button k-primary" id="mapSave">Save map</button>
			<span class="k-form-hint"><cfif isSceneMap>It goes into the scene.<cfelseif URL.otherArgs eq "enclosureEditor">It takes the place of the hero this <cfif isPageCollectionEnclosure>collection<cfelse>post</cfif> has now.<cfelse>It goes into the text, where the cursor is.</cfif></span>
		</div>
	</div>

	<script>
	(function () {
		var starts = <cfoutput>#mapStartsJson#</cfoutput>, STYLES = ["road", "grayscale_dark", "night", "road_shaded_relief", "satellite", "satellite_road_labels"];
		var place = starts.lat || starts.lon ? { address: String(starts.name), lat: starts.lat, lon: starts.lon, bounds: null, zoom: starts.zoom } : null;
		var map = null, ready = false, edited = false;

		function status(text) { $("#mapStatus").text(text || ""); }
		galaxiePlaces.search({ id: "map", keepText: true, say: status, take: function (found) { put(found); if (ready) { galaxiePlaces.azureFit(map, [place]); } } });
		function put(found) { place = found; edited = true; status(""); draw(); }
		var shut = galaxiePlaces.window($("#mapEditor"), {
			title: "Map", lost: "The changes to this map are lost.",
			changed: function () { return edited; },
			close: function () { edited = false; if (map) { galaxiePlaces.azureClose(map); map = null; ready = false; } }
		});

		<!--- One map for the whole window, so the style chosen with its buttons stays when another place is picked. --->
		function draw() {
			if (ready) { galaxiePlaces.azurePins(map, place ? [place] : [], function () { edited = true; }); }
		}
		galaxiePlaces.azureMap("mapMap", $.extend({ center: [-98, 39], zoom: 3 }, STYLES.indexOf(starts.style) > -1 ? { style: starts.style } : {}), STYLES, function (made) {
			map = made;
			galaxiePlaces.azureAsk(made, function () {
				return [["Put the pin here", function (lat, lon) { $("#mapSearch").val(""); put({ address: lat + ", " + lon, lat: lat, lon: lon }); }]];
			});
			ready = true;
			if (place) { galaxiePlaces.azureFit(map, [place]); }
			draw();
		});

		$("#mapSave").on("click", function () {
			if (!place || !ready) {
				status(place ? "The map is still loading. Please try again in a moment." : "Find a place first.");
				return;
			}
			
			<!--- Get the selected zoom and map style --->
			let mapZoom = map.getCamera().zoom;
			let mapStyle = map.getStyle().style;
			
			<!--- Let the user know that we are processing the data --->
			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we create your map.", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" }));
			
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Media.cfc?method=saveMap',
				<!--- Serialize the form --->
				data: {
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					provider: 'Azure Maps',
					isEnclosure: <cfif URL.otherArgs eq 'enclosureEditor'>true<cfelse>false</cfif>,
					<!--- A map is always saved as a new one. --->
					mapId: "",
					<cfif isSceneMap>
					postId: "",
					<cfelseif isPageCollectionEnclosure>
					pageCollectionId: "<cfoutput>#URL.optArgs#</cfoutput>",
					<cfelse>
					postId: "<cfoutput>#URL.optArgs#</cfoutput>",
					</cfif>
					mapType: mapStyle,
					mapZoom: Math.round(mapZoom),
					mapAddress: place.address,
					mapCoordinates: place.lat + ',' + place.lon,
					latitude: place.lat,
					longitude: place.lon
				},
				dataType: "json",
				success: saveMapResponse, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {

				<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveMap function", message: error, icon: "k-ext-error", width: "425px" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					<!--- Do nothing --->
				});		
			});
		});

		function saveMapResponse(response){
			<cfif isSceneMap>
			<!--- A scene's map: back to the Scene editor, which places it. --->
			kendo.ui.ExtWaitDialog.hide();
			try { window.galaxieSceneMapSaved({ mapId: JSON.parse(response.mapId), routes: false, title: place.address }); } catch (e) {}
			shut();
			return;
			</cfif>
			
			<!--- alert(JSON.parse(response.postId)); --->
			var postId = parseInt(response.postId, 10) || 0;
			var mapId = JSON.parse(response.mapId);
			
			<!--- Create our iframe html string --->
			var mapIframeHtml = '<iframe data-type="map" data-id=' + mapId + ' src="<cfoutput>#application.baseUrl#</cfoutput>/preview/maps.cfm?mapId=' + mapId + '&mapType=static" width="768" height="432" allowfullscreen="allowfullscreen"></iframe>';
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
				<!--- Refresh the thumbnail image on the post detail page --->
				if (postId) { reloadEnclosureThumbnailPreview(postId); }
				<!--- Close the wait window that was launched in the calling function. --->
				kendo.ui.ExtWaitDialog.hide();
				<!--- Close this window --->
				shut();
			}, 500);

		}

	})();
	</script>
