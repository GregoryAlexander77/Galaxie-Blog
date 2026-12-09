component displayName="Pod" persistent="true" table="Pod" output="no" hint="ORM logic for the new PageType table" {

	property name="PodId" fieldtype="id" generator="native" setter="false";
	// Many Pods for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Many pods can have one content template. Do not use a cascade argument here. According to Adobe, cascade should not be used with many-to-one relationships.
	property name="ContentTemplateRef" ormtype="int" fieldtype="many-to-one" cfc="ContentTemplate" fkcolumn="ContentTemplateRef" missingrowignored="true";
	property name="PodName" ormtype="string" length="155" default="";
	property name="PodDescription" ormtype="string" length="250" default="";
	property name="PodOrder" ormtype="int";
	property name="Active" ormtype="boolean" default="true";
	// We need an actual date property without the timestamp for the date search.
	property name="Date" ormtype="date";
}
