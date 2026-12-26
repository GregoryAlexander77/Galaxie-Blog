<cfsilent>
<!--- We are going to extract the map using the mapId from the db. --->
<cfparam name="URL.mapId" default="">
<!--- The Journey window's preview (2026-12-25): the draft of the person signed in, before it is saved. --->
<cfif structKeyExists(URL, "journeyDraft") and structKeyExists(session, "journeyDraft") and application.Udf.isLoggedIn()>
	<cfset journey = deserializeJSON(session.journeyDraft)>
	<cfinclude template="journey.cfm"><cfabort>
</cfif>
<!--- A whole number only (2026-12-06): any other value is not found, rather than an error in the Error Log. --->
<cfif not reFind("^[0-9]{1,9}$", URL.mapId)><cfscript>
	cfheader(statuscode="404");
	cfcontent(type="text/plain; charset=utf-8", reset="true");
</cfscript><cfoutput>#application.blog.t("notFound.plain")#</cfoutput><cfabort></cfif>
<!--- One that exists (2026-12-06, owner): a number with no Map behind it is not found too. --->
<cfif isNull(entityLoadByPK("Map", URL.mapId))><cfscript>
	cfheader(statuscode="404");
	cfcontent(type="text/plain; charset=utf-8", reset="true");
</cfscript><cfoutput>#application.blog.t("notFound.plain")#</cfoutput><cfabort></cfif>
<!--- A road trip that plays (2026-12-25, models/services/Journeys.cfc): its own page. A map without one goes on as before. --->
<cfset journey = application.blog.journeys.getJourney(URL.mapId)>
<cfif not structIsEmpty(journey)><cfinclude template="journey.cfm"><cfabort></cfif>
<!--- Either 'static' or 'route' --->
<cfscript>
	param name="URL.mapType" default="static";
	// Either true or false.
	param name="URL.thumbnail" default="false";
	// Setting the mapProvider to a blank string will catch most errors when the mapId is not numeric
	param name="mapProvider" default="";
	// Get the accent color of the selected theme. We will use this to color the map to match the theme.
	accentColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:trim(application.blog.themes.getSelectedKendoTheme()),setting:'accentColor');
	// Manually set the zoom. These maps are quite small and need to zoom out a bit
	previewZoomLevel = 7;
	// Preset our data array
	Data = [];
	if (len(URL.mapId) and isNumeric(URL.mapId)) {
		if (URL.mapType eq 'route') {
			// Get route data
			Data = application.blog.media.getMapRoutesByMapId(URL.mapId);
		} else {
			// Get static map data
			Data = application.blog.media.getMapByMapId(URL.mapId);
		}
		// cfdump var="#Data#"
		mapProvider = Data[1]['MapProvider'];
	}
	// Instantiate the Render.cfc. This will be used to create video and map thumbnails
	RendererObj = createObject("component", application.rendererComponentPath);
	// Get the selected theme
	kendoTheme = application.blog.themes.getSelectedKendoTheme();
</cfscript>
			
</cfsilent>
<!--- No Azure Maps key: say so, instead of an empty frame (2026-12-24). --->
<cfif mapProvider eq 'Azure Maps' and not len(application.azureMapsApiKey)>
	<head>
		<meta charset="utf-8" />
		<meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no" />
	</head>
	<body style="margin: 0; background: #fff; color: #333; font: 16px/1.5 system-ui, sans-serif;">
		<cfoutput>#RendererObj.renderMapNeedsKey()#</cfoutput>
	</body>
<cfelseif mapProvider eq 'Azure Maps'>
	<cfif URL.mapType eq 'route'>
		<cfsilent>
			<!--- Get route data --->
			<cfscript>
				Data = application.blog.media.getMapRoutesByMapId(#URL.mapId#);
				// cfdump var="#Data#"
				// Create a list of waypoints. We need this list to populate the datasource
				param name="wayPointList" default="";
				param name="geoCoordinatesList" default="";
				cfloop(from="1", to=arrayLen(Data), index="i") {
					wayPointList = listAppend(wayPointList, 'waypoint' & i);
					geoCoordinatesList = listAppend(geoCoordinatesList, 'geoCoordinates' & i);
				}
			</cfscript>	
		</cfsilent>
		<head>
			<meta charset="utf-8" />
			<meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no" />
			<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
			<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
			<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
			<!-- The blog asks for the map, so its key isn't in the page. -->
			<cfoutput>#application.blog.mapRequests.scriptTag()#</cfoutput>

			<script>
				var map, datasource;

				function getMap() {
					try {
						<!--- Initialize a map instance. --->
						map = new atlas.Map('myMap', galaxieMaps.options({
							<!--- Azure Maps reverses the order of the geocoordinates used with Bing Maps and uses lon,lat instead of lat,long --->
							center: [<cfoutput>#listLast(Data[1]["GeoCoordinates"])#,#listFirst(Data[1]["GeoCoordinates"])#</cfoutput>],
							zoom: <cfoutput>#previewZoomLevel#</cfoutput>,
							style: 'road_shaded_relief' // Note: satellite_with_roads does not work on it's own when using directions
						}));

						<!--- Wait until the map resources are ready. --->
						map.events.add('ready', function () {
							<!--- Create a data source and add it to the map. --->
							datasource = new atlas.source.DataSource();
							map.sources.add(datasource);

							<!--- Add a layer for rendering the route line and have it render under the map labels. --->
							map.layers.add(new atlas.layer.LineLayer(datasource, null, {
								strokeColor: '#<cfoutput>#accentColor#</cfoutput>',
								strokeWidth: 5,
								lineJoin: 'round',
								lineCap: 'round'
							}), 'labels');

							<!--- Add a layer for rendering point data. --->
							map.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
								iconOptions: {
									image: ['get', 'iconImage'],
									allowOverlap: true,
									ignorePlacement: true
								},
								textOptions: {
									textField: ['get', 'title'],
									offset: [0, 1]
								},
								filter: ['any', ['==', ['geometry-type'], 'Point'], ['==', ['geometry-type'], 'MultiPoint']] //Only render Point or MultiPoints in this layer.
							}));

							<!--- Create our waypoints Note the GeoJSON objects have been switched from Bing Maps to Azure Maps. Now we are using longitude first then latitude instead of the other way around. --->
						<cfloop from="1" to="#arrayLen(Data)#" index="i"><cfoutput>
							<!--- Set the vars --->
							var geoCoordinates#i# = [#listLast(Data[i]["GeoCoordinates"])#,#listFirst(Data[i]["GeoCoordinates"])#];
							var location#i# = '#encodeForJavaScript(Data[i]["Location"])#';
							<!--- Create our waypoints --->
							var waypoint#i# = new atlas.data.Feature(new atlas.data.Point(geoCoordinates#i#), {
								title: location#i#,
								stop: #i#,
								iconImage: <cfif i eq arrayLen(Data)>'pin-red'<cfelse>'pin-blue'</cfif>
							});
						</cfoutput></cfloop>

							<!--- Add the waypoints to the data source. --->
							datasource.add([<cfoutput>#wayPointList#</cfoutput>]);

							<!--- Fit the map window to the bounding box defined by the start and end positions. --->
							map.setCamera({
								bounds: atlas.data.BoundingBox.fromPositions([<cfoutput>#geoCoordinatesList#</cfoutput>]),
								<!--- Padding will essentially zoom out a bit. The default is 50, I am using 100 as I want the destinations on the map to be clearly shown. However, this will cause errors if the map size exceeds the bounds so I am not using it with small map previews. padding: 100 --->
							});

							<!--- Ask for the road between the stops. The blog knows them by the map's id. --->
							galaxieMaps.route({ mapId: <cfoutput>#URL.mapId#</cfoutput> }).then(directions => {
								<!--- Extract the first route from the directions. --->
								const route = directions.routes[0];
								<!--- Combine all leg coordinates into a single array. --->
								const routeCoordinates = route.legs.flatMap(leg => leg.points.map(point => [point.longitude, point.latitude]));
								<!--- Create a LineString from the route path points. --->
								const routeLine = new atlas.data.LineString(routeCoordinates);
								<!--- Add it to the data source. --->
								datasource.add(routeLine);
							}).catch(function (error) { console.log('Error loading the route: ' + error); });

							<!--- What the stops are, and their place cards (2026-12-26). --->
							<cfoutput>#RendererObj.stopsScript(URL.mapId, Data)#</cfoutput>

							<!--- Add the controls Create a zoom control. --->
							map.controls.add(new atlas.control.ZoomControl({
								zoomDelta: parseFloat(1),
								style: "light"
						   }), {
							  position: 'top-right'
							}); 

							<!--- Create the style control --->
							map.controls.add(new atlas.control.StyleControl({
							  mapStyles: ['road', 'road_shaded_relief', 'satellite', 'satellite_road_labels'],
							  layout: 'icons'
							}), {
							  position: 'top-right'
							});  

						});//map.events
					} catch(e) {
						console.log('Error loading Azure Maps: ' + e);
					}
				}
			</script>
			<style>
				html,
				body {
					width: 100%;
					height: 100%;
					padding: 0;
					margin: 0;
				}

				<cfoutput>#chr(35)#</cfoutput>myMap {
					width: 100%;
					height: 100%;
				}
			</style>
		</head>

		<body onload="galaxieMaps.ready(getMap)">
			<div id="myMap"></div>
		</body>
		
	<cfelse><!---<cfif URL.mapType eq 'route'>--->
		<cfsilent>
			<cfscript>
				param name="URL.mapId" default="22";
				getMap = application.blog.media.getMapByMapId(URL.mapId);
				// Set the vars.
				mapId = getMap[1]["MapId"];
				location = getMap[1]["Location"];
				geoCoordinates = getMap[1]["GeoCoordinates"];
				latitude = getMap[1]["Latitude"];
				longitude = getMap[1]["Longitude"];
				zoom = getMap[1]["Zoom"];
				customMarkerUrl = getMap[1]["CustomMarkerUrl"];
				outlineMap = getMap[1]["OutlineMap"];
				hasMapRoutes = getMap[1]["HasMapRoutes"];
				// These vars may not be present
				topLeftPointLat = getMap[1]["TopLeftLatitude"];
				topLeftPointLon = getMap[1]["TopLeftLongitude"];
				btmRightPointLat = getMap[1]["BottomRightLatitude"];
				btmRightPointLon = getMap[1]["BottomRightLongitude"];
			</cfscript>
		</cfsilent>
		<head>
			<meta charset="utf-8" />
			<meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no" />
			<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
			<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
			<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
			<!-- The blog asks for the map, so its key isn't in the page. -->
			<cfoutput>#application.blog.mapRequests.scriptTag()#</cfoutput>

			<script>

				function getMap<cfoutput>#mapId#</cfoutput>() {
				
					try {

						<!--- Set the necessary valus from the database --->
						var location<cfoutput>#mapId#</cfoutput> = '<cfoutput>#location#</cfoutput>';
						var lat = <cfoutput>#latitude#</cfoutput>;
						var lon = <cfoutput>#longitude#</cfoutput>;

						<!--- Camera positions --->
						<cfif len(topLeftPointLat)>var topLeftPointLat = <cfoutput>#topLeftPointLat#</cfoutput>;</cfif>
						<cfif len(topLeftPointLon)>var topLeftPointLon = <cfoutput>#topLeftPointLon#</cfoutput>;</cfif>
						<cfif len(btmRightPointLat)>var btmRightPointLat = <cfoutput>#btmRightPointLat#</cfoutput>;</cfif>
						<cfif len(btmRightPointLon)>var btmRightPointLon = <cfoutput>#btmRightPointLon#</cfoutput>;</cfif>

						<!--- Initialize a map instance. --->
						map<cfoutput>#mapId#</cfoutput> = new atlas.Map('staticMap<cfoutput>#mapId#</cfoutput>', galaxieMaps.options({
						<cfif !len(topLeftPointLat)>center: [Number(lon),Number(lat)],// Use the number function to ensure that the coordinates are numeric!
							zoom: <cfoutput>#previewZoomLevel#</cfoutput></cfif>
						}));

						<!--- Wait until the map resources are ready. --->
						map<cfoutput>#mapId#</cfoutput>.events.add('ready', function () {
							<!--- Load the custom image icon into the map resources. This must be done immediately after the ready event --->
							map<cfoutput>#mapId#</cfoutput>.imageSprite.add('map-marker', '<cfoutput>#application.defaultAzureMapsCursor#</cfoutput>').then(function () {
								<!--- Create a data source to store the data in. --->
								datasource = new atlas.source.DataSource();
								<!--- Add the datasource --->
								map<cfoutput>#mapId#</cfoutput>.sources.add(datasource);
								<!--- Add a layer for rendering point data. --->
								map<cfoutput>#mapId#</cfoutput>.layers.add(new atlas.layer.SymbolLayer(datasource));
								<!--- Remove any previous added data from the map. --->
								datasource.clear();
								<!--- Create a point feature to mark the selected location. --->
								datasource.add(new atlas.data.Feature(new atlas.data.Point([lon,lat])));
							<cfif len(topLeftPointLat)>
								<!--- Zoom the map into the selected location. --->
								map<cfoutput>#mapId#</cfoutput>.setCamera({
									bounds: [
										<cfif len(topLeftPointLon)>topLeftPointLon,</cfif>
										<cfif len(btmRightPointLat)>btmRightPointLat,</cfif>
										<cfif len(btmRightPointLon)>btmRightPointLon,</cfif>
										<cfif len(topLeftPointLat)>topLeftPointLat</cfif>
									],
									padding: 0
								});//map<cfoutput>#mapId#</cfoutput>.setCamera
							</cfif>
								<!--- Add the controls --- Create a zoom control. --->
								map<cfoutput>#mapId#</cfoutput>.controls.add(new atlas.control.ZoomControl({
									zoomDelta: parseFloat(1),
									style: "light"
							   }), {
								  position: 'top-right'
								}); 

								<!--- Create the style control --->
								map<cfoutput>#mapId#</cfoutput>.controls.add(new atlas.control.StyleControl({
								  mapStyles: ['road', 'grayscale_dark', 'night', 'road_shaded_relief', 'satellite', 'satellite_road_labels'],
								  layout: 'icons'
								}), {
								  position: 'top-right'
								});  

								<!--- Add the custom marker and label. --->
								map<cfoutput>#mapId#</cfoutput>.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
									iconOptions: {
										<!--- Pass in the id of the custom icon that was loaded into the map resources. --->
										image: 'map-marker',
										<!--- Scale the size of the icon. --->
										size: 0.5
									},
									textOptions: {
									<!--- Get the label --->
									textField: location<cfoutput>#mapId#</cfoutput>,
									<!--- Offset the text so that it appears below the icon. --->
									offset: [0, 2] 
									}
								}));//map<cfoutput>#mapId#</cfoutput>.layers...
							});//map<cfoutput>#mapId#</cfoutput>.imageSprite.add...
						})//map<cfoutput>#mapId#</cfoutput>.events
					} catch(e) {
						console.log('Error loading Azure Maps: ' + e);
					}
				}//getMap<cfoutput>#mapId#</cfoutput>

			</script>
			<style>
				html,
				body {
					width: 100%;
					height: 100%;
					padding: 0;
					margin: 0;
				}

				#staticMap<cfoutput>#mapId#</cfoutput> {
					width: 100%;
					height: 100%;
				}
			</style>
			
		</head>

		<!-- Load the map using the body -->
		<body onload="galaxieMaps.ready(getMap<cfoutput>#mapId#</cfoutput>)">
			<div id="staticMap<cfoutput>#mapId#</cfoutput>"></div>
		</body>
		
	</cfif><!---<cfif URL.mapType eq 'route'>--->	
	
<cfelseif mapProvider eq 'Bing Maps'>
	<!---*********************************************************** Bing Maps ***********************************************************--->
	<!---*********************************************************** Map Route ***********************************************************--->
	<cfif URL.mapType eq 'route'>
		<script type='text/javascript'>
            function loadMapScenario() {
				try {
					var map = new Microsoft.Maps.Map(document.getElementById('map<cfoutput>#URL.mapId#</cfoutput>'), {
					<cfif arrayLen(Data)>
						center: new Microsoft.Maps.Location(<cfoutput>#Data[1]['GeoCoordinates']#</cfoutput>),
					</cfif>
						zoom: <cfoutput>#previewZoomLevel#</cfoutput>
					});

				<cfif isDefined("URL.thumbnail") and URL.thumbnail eq 'true'>
					map.setOptions({
						showLocateMeButton: false,
						showMapTypeSelector: false,
						showZoomButtons: false,
						showScalebar: false
					});
				</cfif>

					Microsoft.Maps.loadModule('Microsoft.Maps.Directions', function () {
						var directionsManager = new Microsoft.Maps.Directions.DirectionsManager(map);
						<!--- Set Route Mode to driving --->
						directionsManager.setRequestOptions({ routeMode: Microsoft.Maps.Directions.RouteMode.driving });
						<!--- Create our waypoints --->
					<cfloop from="1" to="#arrayLen(Data)#" index="i"><cfoutput>
						var waypoint#i# = new Microsoft.Maps.Directions.Waypoint({ address: '#Data[i]["Location"]#', location: new Microsoft.Maps.Location(#Data[i]['GeoCoordinates']#) });
						directionsManager.addWaypoint(waypoint#i#);
					</cfoutput></cfloop>
						<!--- Set the element in which the itinerary will be rendered directionsManager.setRenderOptions({ itineraryContainer: document.getElementById('printoutPanel') }); --->
						directionsManager.calculateDirections();
					});
                } catch(e){
					console.log = 'Issue loading Bing Maps. Error: ' + e;
				}
            }
        </script>
		
		<!--- Content containers --->
        <div id='printoutPanel'></div>
        <div id='map<cfoutput>#URL.mapId#</cfoutput>' style='width: 100vw; height: 100vh;'></div>
		
        <script type='text/javascript' src='https://www.bing.com/api/maps/mapcontrol?key=<cfoutput>#application.bingMapsApiKey#</cfoutput>&callback=loadMapScenario' async defer></script>
	<cfelse><!---<cfif URL.mapType eq 'route'>--->
		<!---*********************************************************** Static Map ***********************************************************--->
		<script type='text/javascript'>
			function GetMap() {
				try {
					var map = new Microsoft.Maps.Map(document.getElementById('map<cfoutput>#URL.mapId#</cfoutput>'), {
					<cfif arrayLen(Data)>
						center: new Microsoft.Maps.Location(<cfoutput>#Data[1]['GeoCoordinates']#</cfoutput>),
						<cfif len(Data[1]['MapType'])>mapTypeId: Microsoft.Maps.MapTypeId.<cfoutput>#Data[1]['MapType']#</cfoutput>,</cfif>
					</cfif>
						zoom: <cfoutput>#previewZoomLevel#</cfoutput>
					});

					var center = map.getCenter();

				<cfif isDefined("URL.thumbnail") and URL.thumbnail eq 'true'>
					map.setOptions({
						showLocateMeButton: false,
						showMapTypeSelector: false,
						showZoomButtons: false,
						showScalebar: false
					});
				</cfif>

				<cfif arrayLen(Data) and len(Data[1]["CustomMarkerUrl"])>
					<!--- Create custom Pushpin --->
					var pin = new Microsoft.Maps.Pushpin(center, {
						icon: '<cfoutput>Data[1]["CustomMarkerUrl"]</cfoutput>',
						anchor: new Microsoft.Maps.Point(12, 39)
					});
				<cfelse>
					<!--- Create custom Pushpin --->
					var pin = new Microsoft.Maps.Pushpin(center, {
						anchor: new Microsoft.Maps.Point(12, 39)
					});
				</cfif>

					<!--- Add the pushpin to the map --->
					map.entities.push(pin);

					var geoDataRequestOptions = {
						entityType: 'PopulatedPlace',
						getAllPolygons: true
					};
					Microsoft.Maps.loadModule('Microsoft.Maps.SpatialDataService', function () {
						<!--- Use the GeoData API manager to get the boundary --->
						var polygonStyle = {
							fillColor: 'rgba(161,224,255,0.4)',
							strokeColor: '#a495b2',
							strokeThickness: 2
						};

					<cfif arrayLen(Data)>
						Microsoft.Maps.SpatialDataService.GeoDataAPIManager.getBoundary('<cfoutput>#Data[1]['Location']#</cfoutput>', geoDataRequestOptions, map, function (data) {
							if (data.results && data.results.length > 0) {
								map.entities.push(data.results[0].Polygons);
							}
						}, polygonStyle, function errCallback(networkStatus, statusMessage) {
							console.log(networkStatus);
							console.log(statusMessage);
						});
					</cfif>
					});
				 } catch(e){
					console.log = 'Issue loading Bing Maps. Error: ' + e;
				}
			}
		</script>
		<script type='text/javascript' src='https://www.bing.com/api/maps/mapcontrol?callback=GetMap&key=<cfoutput>#application.bingMapsApiKey#</cfoutput>' async defer></script>

		<div id="map<cfoutput>#URL.mapId#</cfoutput>" style="width:100vw;height:100vh;"></div>
	</cfif><!---<cfif URL.mapType eq 'route'>--->
</cfif>