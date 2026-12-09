component displayName="PluginSetting" persistent="true" table="PluginSetting" output="no" hint="One setting of a plugin (2026-11-23), kept through PluginContext getSetting and setSetting. Galaxie's own settings about plugins use the plugin name _galaxie." {

	property name="PluginSettingId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="PluginName" ormtype="string" length="100" default="";
	property name="SettingName" ormtype="string" length="100" default="";
	// Up to 4,000 characters (a long text type differs on each database; see DatabaseOrmTypes.cfc).
	property name="SettingValue" ormtype="string" length="4000" default="";
}
