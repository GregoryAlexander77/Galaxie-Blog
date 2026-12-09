component displayName="PostTagLookup" persistent="true" table="PostTagLookup" output="no" hint="ORM logic for the new PostTagLookup table" {

	property name="PostTagLookupId" fieldtype="id" generator="native" setter="false";
	// There can be many posts and categories
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" singularname="Post" cascade="all";
	property name="TagRef" ormtype="int" fieldtype="many-to-one" cfc="Tag" fkcolumn="TagRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
