<cfcomponent displayName="WebhookDelivery" persistent="true" table="WebhookDelivery" output="no" hint="One message to one webhook (2026-11-22): what was sent, how many tries, and what the other side answered. The last 50 per webhook are kept.">

	<cfproperty name="WebhookDeliveryId" fieldtype="id" generator="native" setter="false">
	<cfproperty name="WebhookRef" ormtype="int" default="0">
	<cfproperty name="Event" ormtype="string" length="60" default="">
	<!--- The same id on every try, so the receiver can tell a retry from a new event. --->
	<cfproperty name="EventId" ormtype="string" length="36" default="">
	<!--- The JSON that is sent (small: ids and a few values). --->
	<cfproperty name="Payload" ormtype="string" length="4000" default="">
	<cfproperty name="Attempts" ormtype="int" default="0">
	<!--- pending, sent, failed (will try again), gaveUp --->
	<cfproperty name="Status" ormtype="string" length="20" default="pending">
	<cfproperty name="ResponseCode" ormtype="int" default="0">
	<cfproperty name="ResponseText" ormtype="string" length="500" default="">
	<cfproperty name="NextAttemptAt" ormtype="timestamp">
	<cfproperty name="Created" ormtype="timestamp">
	<cfproperty name="SentAt" ormtype="timestamp">

</cfcomponent>
