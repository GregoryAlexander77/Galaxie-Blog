<cfcomponent displayName="Plugin" persistent="true" table="Plugin" output="no" hint="A plugin this blog knows about (2026-11-23): whether it is on, who turned it on, and why it was turned off if it failed. The plugin itself is the folder plugins/<Name>/ (models/services/Plugins.cfc).">

	<cfproperty name="PluginId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="BlogRef" ormtype="int" default="0">
	<!--- The plugin's folder name. --->
	<cfproperty name="Name" ormtype="string" length="100" default="">
	<cfproperty name="Enabled" ormtype="boolean" default="false">
	<cfproperty name="EnabledAt" ormtype="timestamp">
	<cfproperty name="EnabledBy" ormtype="string" length="100" default="">
	<cfproperty name="LastError" ormtype="string" length="1000" default="">
	<cfproperty name="LastErrorAt" ormtype="timestamp">

</cfcomponent>
