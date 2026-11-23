<cfcomponent displayName="ApiChange" persistent="true" table="ApiChange" output="no" hint="One change to a post or page (2026-11-23): what the public API's /changes answers, so an integration can ask what changed since it last looked instead of reading everything again. Written from the blog's events (PublicApi.cfc); kept for 90 days.">

	<cfproperty name="ApiChangeId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="BlogRef" ormtype="int" default="0">
	<!--- post.published, post.updated, post.unpublished or post.deleted. --->
	<cfproperty name="Event" ormtype="string" length="60" default="">
	<cfproperty name="PostRef" ormtype="int" default="0">
	<cfproperty name="Occurred" ormtype="timestamp">

</cfcomponent>
