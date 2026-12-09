component displayName="RssFeed" persistent="true" table="RssFeed" output="no" hint="ORM logic for the new RssFeed table" {

	property name="RssFeedId" fieldtype="id" generator="native" setter="false";
	// Many Pages for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Psuedo column that will not be placed into the actual database. We are using the PostRssFeed table as an intermediatory table to store the many to many relationships between a post and a RSS feed. We are not using the category and tag tables here as this is already available when selecting posts for an rss feed
	property name="Posts" singularname="Post" ormtype="int" fieldtype="many-to-many" cfc="Post" fkcolumn="RssFeedRef" inversejoincolumn="PostRef" linktable="PostRssFeed" type="array" cascade="all" inverse="true" missingRowIgnored="true";

	property name="RssFeedName" ormtype="string" length="155" default="";
	property name="RssFeedDescription" ormtype="string" length="250" default="";
	property name="RssFeedUrl" ormtype="string" length="250" default="";
	property name="Active" ormtype="boolean" default="false";
	// We need an actual date property without the timestamp for the date search.
	property name="Date" ormtype="date";
}
