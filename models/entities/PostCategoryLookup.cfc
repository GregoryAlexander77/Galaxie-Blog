component displayName="PostCategoryLookup" persistent="true" table="PostCategoryLookup" output="no" hint="ORM logic for the new PostCategoryLookup table" {

	property name="PostCategoryLookupId" fieldtype="id" generator="native" setter="false";
	// There can be many posts and categories
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" singularname="Post" cascade="all";
	property name="CategoryRef" ormtype="int" fieldtype="many-to-one" cfc="Category" fkcolumn="CategoryRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
