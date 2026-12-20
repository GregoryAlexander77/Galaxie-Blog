component displayName="Category" persistent="true" table="Category" output="no" hint="ORM logic for the new Category table" {

	property name="CategoryId" fieldtype="id" generator="native" setter="false";
	// Many categories for one blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	property name="ParentCategoryRef" ormtype="int" default="0" hint="A parent categoryId is null or 0, otherwise put in the categoryId of the parent";
	property name="CategorySubLevel" ormtype="int" default="1" hint="If the category is a parent, the level will be one, if a subcategory of a parent, 2, if a subcategory of the first child, 3, etc, etc.";
	// This is a psuedo column used by the object that will not be placed into the actual database. We are using the PostCategoryLookup table as an intermediatory table to store the many to many relationsships between a post and a category. This is different than all of the other relationship types.
	property name="Posts" singularname="Post" ormtype="int" fieldtype="many-to-many" cfc="Post" fkcolumn="CategoryRef" inversejoincolumn="PostRef" linktable="PostCategoryLookup" type="array" cascade="all" inverse="true" missingRowIgnored="true";
	property name="CategoryUuid" ormtype="string" length="75" default="";
	property name="CategoryAlias" ormtype="string" length="75" default="";
	property name="CategoryName" ormtype="string" column="Category" length="125" default="";
	property name="CategoryDesc" ormtype="string" length="1250" default="";
	property name="CategoryIcon" ormtype="string" length="220" default="A category may have an optional associated icon image. This is generally used when creating category icons on a landing page.";
	property name="CategoryThumbnail" ormtype="string" length="220" default="A category may have an optional associated thumbnail image. This is generally used when creating category thumbnail images on a landing page.";
	property name="CategoryLink" ormtype="string" length="220" default="A category may have an optional external link. If provided, this will override the link that is automatically generated";
	property name="Date" ormtype="timestamp";
}
