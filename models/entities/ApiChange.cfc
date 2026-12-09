component displayName="ApiChange" persistent="true" table="ApiChange" output="no" hint="One change to a post or page (2026-11-23): what the public API's /changes answers, so an integration can ask what changed since it last looked instead of reading everything again. Written from the blog's events (PublicApi.cfc); kept for 90 days." {

	property name="ApiChangeId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// post.published, post.updated, post.unpublished or post.deleted.
	property name="Event" ormtype="string" length="60" default="";
	property name="PostRef" ormtype="int" default="0";
	property name="Occurred" ormtype="timestamp";
}
