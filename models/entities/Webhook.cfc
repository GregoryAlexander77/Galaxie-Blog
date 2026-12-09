component displayName="Webhook" persistent="true" table="Webhook" output="no" hint="An outgoing webhook (2026-11-22, Integrations window): an address the blog tells when something happens, which events, and the secret its messages are signed with (stored encrypted, like the other secrets)." {

	property name="WebhookId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="Name" ormtype="string" length="100" default="";
	property name="Url" ormtype="string" length="500" default="";
	// The events it gets, as a comma list ("post.published,comment.approved"), or * for every event.
	property name="Events" ormtype="string" length="1000" default="*";
	// Encrypted (SignIn.cfc encryptText); never sent to the browser after it is first shown.
	property name="Secret" ormtype="string" length="500" default="";
	property name="Active" ormtype="boolean" default="true";
	// Set when a delivery fails, cleared when one goes through; a day of failing gives the admins a notice.
	property name="FailingSince" ormtype="timestamp";
	property name="FailingNoticeSent" ormtype="boolean" default="false";
	property name="LastDeliveryAt" ormtype="timestamp";
	property name="LastStatus" ormtype="string" length="20" default="";
	property name="Created" ormtype="timestamp";
}
