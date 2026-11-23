<cfcomponent displayName="PluginSetting" persistent="true" table="PluginSetting" output="no" hint="One setting of a plugin (2026-11-23), kept through PluginContext getSetting and setSetting. Galaxie's own settings about plugins use the plugin name _galaxie.">

	<cfproperty name="PluginSettingId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="BlogRef" ormtype="int" default="0">
	<cfproperty name="PluginName" ormtype="string" length="100" default="">
	<cfproperty name="SettingName" ormtype="string" length="100" default="">
	<!--- Up to 4,000 characters (a long text type differs on each database; see DatabaseOrmTypes.cfc). --->
	<cfproperty name="SettingValue" ormtype="string" length="4000" default="">

</cfcomponent>
