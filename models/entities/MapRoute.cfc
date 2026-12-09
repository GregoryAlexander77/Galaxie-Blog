component displayName="MapRoute" persistent="true" table="MapRoute" output="no" hint="ORM logic for the new MapRoute table. This table stores bing waypoionts" {

	property name="MapRouteId" fieldtype="id" generator="native" setter="false";
	// Many routes to one map
	property name="MapRef" ormtype="int" fieldtype="many-to-one" cfc="Map" fkcolumn="MapRef" cascade="all" missingrowignored="false" hint="Foreign Key to the Map.MapId";
	property name="Location" ormtype="string" default="" length="255";
	property name="GeoCoordinates" ormtype="string" default="" length="100";
	property name="Latitude" ormtype="string" default="" length="50";
	property name="Longitude" ormtype="string" default="" length="50";
	property name="Date" ormtype="timestamp";
}
