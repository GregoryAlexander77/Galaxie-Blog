<cfcomponent displayName="ApiToken" persistent="true" table="ApiToken" output="no" hint="A token for the public API (2026-11-23, Integrations window): who it is for, what it may read, and when it was last used. Only a hash of the token is kept; the token itself is shown once, when it is made.">

	<cfproperty name="ApiTokenId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="BlogRef" ormtype="int" default="0">
	<!--- What the owner called it ("My phone app"). --->
	<cfproperty name="Name" ormtype="string" length="100" default="">
	<!--- SHA-256 of the token, lower-case hex. The token can't be read back from it. --->
	<cfproperty name="TokenHash" ormtype="string" length="64" default="">
	<!--- The first characters of the token, so the window can show which one it is ("glx_3f9a..."). --->
	<cfproperty name="TokenStart" ormtype="string" length="12" default="">
	<!--- What it may read beyond the public parts, as a comma list: comments, changes. --->
	<cfproperty name="Scopes" ormtype="string" length="500" default="">
	<!--- Web sites whose pages may call the API with this token from the browser (CORS), one per line or comma. Empty = none. --->
	<cfproperty name="AllowedOrigins" ormtype="string" length="1000" default="">
	<cfproperty name="Created" ormtype="timestamp">
	<cfproperty name="LastUsed" ormtype="timestamp">
	<!--- Set when revoked; a revoked token is refused at once. --->
	<cfproperty name="RevokedAt" ormtype="timestamp">

</cfcomponent>
