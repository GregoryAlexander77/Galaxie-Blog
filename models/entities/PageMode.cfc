component displayName="PageMode" persistent="true" table="PageMode" output="no" hint="ORM logic for the new PageMode table" {

	property name="PageModeId" fieldtype="id" generator="native" setter="false";
	// Many Pages for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	property name="PageModeAlias" ormtype="string" length="155" default="";
	property name="PageModeName" ormtype="string" length="155" default="";
	property name="PageModeDescription" ormtype="string" length="250" default="";
	// We need an actual date property without the timestamp for the date search.
	property name="Date" ormtype="date";
}
