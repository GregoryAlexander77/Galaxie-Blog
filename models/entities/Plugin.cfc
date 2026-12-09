component displayName="Plugin" persistent="true" table="Plugin" output="no" hint="A plugin this blog knows about (2026-11-23): whether it is on, who turned it on, and why it was turned off if it failed. The plugin itself is the folder plugins/<Name>/ (models/services/Plugins.cfc)." {

	property name="PluginId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// The plugin's folder name.
	property name="Name" ormtype="string" length="100" default="";
	property name="Enabled" ormtype="boolean" default="false";
	property name="EnabledAt" ormtype="timestamp";
	property name="EnabledBy" ormtype="string" length="100" default="";
	property name="LastError" ormtype="string" length="1000" default="";
	property name="LastErrorAt" ormtype="timestamp";
}
