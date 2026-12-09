component displayName="PostRssFeed" persistent="true" table="PostRssFeed" output="no" hint="ORM logic for the new PostRssFeed table" {

	property name="PostRssFeedId" fieldtype="id" generator="native" setter="false";
	// There can be many posts and categories
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" singularname="Post" cascade="all";
	property name="RssFeedRef" ormtype="int" fieldtype="many-to-one" cfc="RssFeed" fkcolumn="RssFeedRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
