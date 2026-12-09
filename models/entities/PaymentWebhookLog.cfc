component displayName="PaymentWebhookLog" persistent="true" table="PaymentWebhookLog" output="no" hint="Every payment webhook received (2026-10-15): the provider's event id, so a repeated delivery is acted on once, whether its signature checked out, and what was done. See api/stripeWebhook.cfm and models/Payments.cfc." {

	property name="PaymentWebhookLogId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="Provider" ormtype="string" length="20" default="stripe";
	property name="EventId" ormtype="string" length="255" default="";
	property name="EventType" ormtype="string" length="100" default="";
	property name="SignatureValid" ormtype="boolean" default="false";
	// What was done with it, in a few words (never secrets).
	property name="Result" ormtype="string" length="500" default="";
	property name="TestMode" ormtype="boolean" default="true";
	property name="Received" ormtype="timestamp";
}
