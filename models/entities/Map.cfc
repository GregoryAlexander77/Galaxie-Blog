component displayName="Map" persistent="true" table="Map" output="no" hint="ORM logic for the new Map table." {

	property name="MapId" fieldtype="id" generator="native" setter="false";
	// The MapRoutes column below is a psuedo column that is used by this object. There one map with many routes
	property name="MapRoutes" singularname="MapRoute" ormtype="int" fieldtype="one-to-many" cfc="MapRoute" fkcolumn="MapRef" type="array" cascade="all" inverse="true" missingRowIgnored="true";
	// Many map types to one map
	property name="MapTypeRef" ormtype="int" fieldtype="many-to-one" cfc="MapType" fkcolumn="MapTypeRef" cascade="all" missingrowignored="true" hint="Foreign Key to the MapType.MapTypeId";
	// There are many maps with one provider
	property name="MapProviderRef" ormtype="int" fieldtype="many-to-one" cfc="MapProvider" fkcolumn="MapProviderRef" cascade="all" missingrowignored="true" hint="Foreign Key to the MapProvider.MapProviderId";
	// Don't cascade delete the post
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" missingrowignored="true" hint="Foreign Key to the Post.PostId";
	// A map can instead belong to a Page Collection's hero enclosure rather than a Post - mutually exclusive with PostRef. Don't cascade delete the collection.
	property name="PageCollectionRef" ormtype="int" fieldtype="many-to-one" cfc="PageCollection" fkcolumn="PageCollectionRef" missingrowignored="true" hint="Foreign Key to the PageCollection.PageCollectionId";
	property name="HasMapRoutes" ormtype="boolean" default="false";
	property name="MapName" ormtype="string" default="" length="75";
	property name="MapTitle" ormtype="string" default="" length="255";
	property name="Location" ormtype="string" default="" length="125";
	property name="GeoCoordinates" ormtype="string" default="" length="255" hint="Bing maps latitude longitude string";
	property name="MaxZoom" ormtype="int" default="20";
	property name="Zoom" ormtype="int" default="15";
	property name="Latitude" ormtype="string" default="" length="75";
	property name="Longitude" ormtype="string" default="" length="75";
	property name="TopLeftLatitude" ormtype="string" default="" length="75" hint="Azure Maps uses a camera position based upon screen geocoordinates instead of a zoom when using static maps.";
	property name="TopLeftLongitude" ormtype="string" default="" length="75" hint="Azure Maps uses a camera position based upon screen geocoordinates instead of a zoom when using static maps.";
	property name="BottomRightLatitude" ormtype="string" default="" length="75" hint="Azure Maps uses a camera position based upon screen geocoordinates instead of a zoom when using static maps.";
	property name="BottomRightLongitude" ormtype="string" default="" length="75" hint="Azure Maps uses a camera position based upon screen geocoordinates instead of a zoom when using static maps.";
	property name="OutlineMap" ormtype="boolean" default="false";
	property name="CustomMarkerUrl" ormtype="string" default="" length="255";
	property name="TileSourceUrl" ormtype="string" default="" length="255";
	property name="TileSourceBounds" ormtype="string" default="" length="255";
	property name="TileSourceMinZoom" ormtype="int" default="1";
	property name="TileSourceMaxZoom" ormtype="int" default="20";
	property name="TileSourceZoom" ormtype="int" default="15";
	property name="Date" ormtype="timestamp";
}
