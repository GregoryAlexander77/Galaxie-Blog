component displayName="SearchQuery" persistent="true" table="SearchQuery" output="no" hint="ORM logic for the new SearchQuery table. This will keep track of all of the search queries made." {

	property name="SearchQueryId" fieldtype="id" generator="native" setter="false";
	// There can be many searches for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Store the IP address and other user information
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" cascade="all";
	property name="SearchQueryString" ormtype="string" column="SearchQuery" default="" length="255" hint="The search query";
	property name="Date" ormtype="timestamp";
}
