component displayName="MapType" persistent="true" table="MapType" output="no" hint="ORM logic for the new MapType table." {

	property name="MapTypeId" fieldtype="id" generator="native" setter="false";
	// I don't want a relationship here. I only have this column in order to limit records to a map provider
	property name="MapProviderRef" ormtype="int";
	property name="MapTypeName" ormtype="string" column="MapType" default="" length="255";
	property name="Date" ormtype="timestamp";
}
