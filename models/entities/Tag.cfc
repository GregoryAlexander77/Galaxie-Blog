component displayName="Tag" persistent="true" table="Tag" output="no" hint="ORM logic for the new Tag table" {

	property name="TagId" fieldtype="id" generator="native" setter="false";
	// Many categories for one blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// This is a psuedo column used by the object that will not be placed into the actual database. We are using the PostCategoryLookup table as an intermediatory table to store the many to many relationsships between a post and a category. This is different than all of the other relationship types.
	property name="Posts" singularname="Post" ormtype="int" fieldtype="many-to-many" cfc="Post" fkcolumn="TagRef" inversejoincolumn="PostRef" linktable="PostTagLookup" type="array" cascade="all" inverse="true" missingRowIgnored="true";
	property name="TagUuid" ormtype="string" length="75" default="";
	property name="TagAlias" ormtype="string" length="75" default="";
	property name="TagName" ormtype="string" column="Tag" length="125" default="";
	property name="TagDesc" ormtype="string" length="1250" default="";
	property name="Date" ormtype="timestamp";
}
