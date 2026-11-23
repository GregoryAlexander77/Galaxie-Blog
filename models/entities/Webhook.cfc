<cfcomponent displayName="Webhook" persistent="true" table="Webhook" output="no" hint="An outgoing webhook (2026-11-22, Integrations window): an address the blog tells when something happens, which events, and the secret its messages are signed with (stored encrypted, like the other secrets).">

	<cfproperty name="WebhookId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="BlogRef" ormtype="int" default="0">
	<cfproperty name="Name" ormtype="string" length="100" default="">
	<cfproperty name="Url" ormtype="string" length="500" default="">
	<!--- The events it gets, as a comma list ("post.published,comment.approved"), or * for every event. --->
	<cfproperty name="Events" ormtype="string" length="1000" default="*">
	<!--- Encrypted (SignIn.cfc encryptText); never sent to the browser after it is first shown. --->
	<cfproperty name="Secret" ormtype="string" length="500" default="">
	<cfproperty name="Active" ormtype="boolean" default="true">
	<!--- Set when a delivery fails, cleared when one goes through; a day of failing gives the admins a notice. --->
	<cfproperty name="FailingSince" ormtype="timestamp">
	<cfproperty name="FailingNoticeSent" ormtype="boolean" default="false">
	<cfproperty name="LastDeliveryAt" ormtype="timestamp">
	<cfproperty name="LastStatus" ormtype="string" length="20" default="">
	<cfproperty name="Created" ormtype="timestamp">

</cfcomponent>
