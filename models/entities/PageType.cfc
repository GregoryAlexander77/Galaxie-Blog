component displayName="PageType" persistent="true" table="PageType" output="no" hint="ORM logic for the new PageType table" {

	property name="PageTypeId" fieldtype="id" generator="native" setter="false";
	// Many Pages for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	property name="PageTypeName" ormtype="string" length="155" default="";
	property name="PageTypeDescription" ormtype="string" length="250" default="";
	// We need an actual date property without the timestamp for the date search.
	property name="Date" ormtype="date";
}
