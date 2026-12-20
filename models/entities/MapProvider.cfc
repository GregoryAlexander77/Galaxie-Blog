component displayName="MapProvider" persistent="true" table="MapProvider" output="no" hint="ORM logic for the new MapProvider table." {

	property name="MapProviderId" fieldtype="id" generator="native" setter="false";
	property name="MapProviderName" ormtype="string" column="MapProvider" default="" length="75" hint="Currently only Bing. May support Google maps in the future";
	property name="Date" ormtype="timestamp";
}
