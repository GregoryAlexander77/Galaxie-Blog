component displayName="WebhookDelivery" persistent="true" table="WebhookDelivery" output="no" hint="One message to one webhook (2026-11-22): what was sent, how many tries, and what the other side answered. The last 50 per webhook are kept." {

	property name="WebhookDeliveryId" fieldtype="id" generator="native" setter="false";
	property name="WebhookRef" ormtype="int" default="0";
	property name="Event" ormtype="string" length="60" default="";
	// The same id on every try, so the receiver can tell a retry from a new event.
	property name="EventId" ormtype="string" length="36" default="";
	// The JSON that is sent (small: ids and a few values).
	property name="Payload" ormtype="string" length="4000" default="";
	property name="Attempts" ormtype="int" default="0";
	// pending, sent, failed (will try again), gaveUp
	property name="Status" ormtype="string" length="20" default="pending";
	property name="ResponseCode" ormtype="int" default="0";
	property name="ResponseText" ormtype="string" length="500" default="";
	property name="NextAttemptAt" ormtype="timestamp";
	property name="Created" ormtype="timestamp";
	property name="SentAt" ormtype="timestamp";
}
