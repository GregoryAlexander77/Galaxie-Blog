component displayName="Booking" persistent="true" table="Booking" output="no" hint="A time a visitor booked with the blog owner (2026-10-14). Times are kept as wall-clock times in the blog's time zone (StartLocal, EndLocal, 'yyyy-mm-dd HH:mm'), which is what the owner's hours and every comparison use, so daylight saving changes never move a booking; StartUtc is the same moment for calendars and emails. The payment fields are here from the start (the Stripe step fills them). Managed by models/Bookings.cfc." {

	property name="BookingId" fieldtype="id" generator="native" setter="false";
	// Plain numbers, not ORM relationships (as in WebForm.cfc), so deleting a type or location never cascades to bookings.
	property name="BlogRef" ormtype="int" default="0";
	property name="BookingTypeRef" ormtype="int" default="0";
	// The way to meet the visitor chose.
	property name="LocationOptionRef" ormtype="int" default="0";
	property name="StartLocal" ormtype="string" length="16" default="";
	property name="EndLocal" ormtype="string" length="16" default="";
	// The blog's time zone when it was booked, eg. America/Los_Angeles.
	property name="TimeZone" ormtype="string" length="64" default="";
	// ISO 8601 UTC, eg. 2026-10-20T17:00:00Z.
	property name="StartUtc" ormtype="string" length="25" default="";
	// The visitor's own time zone, to show times to them in their zone in emails.
	property name="VisitorTimeZone" ormtype="string" length="64" default="";
	// Copies of the type's buffers when booked, so later changes to the type don't move what this booking blocks.
	property name="BufferBeforeMinutes" ormtype="int" default="0";
	property name="BufferAfterMinutes" ormtype="int" default="0";
	property name="PartySize" ormtype="int" default="1";
	property name="Name" ormtype="string" length="255" default="";
	property name="Email" ormtype="string" length="255" default="";
	property name="Phone" ormtype="string" length="50" default="";
	// The intake answers, a WebFormSubmission; 0 = none.
	property name="WebFormSubmissionRef" ormtype="int" default="0";
	// pending (waiting for the owner's approval, or later for payment), confirmed, cancelled, completed, noShow
	property name="Status" ormtype="string" length="20" default="confirmed";
	// Payments (the Stripe step): none, pending, depositPaid, paid, refunded, partlyRefunded, expired
	property name="PaymentStatus" ormtype="string" length="20" default="none";
	property name="PaymentChoice" ormtype="string" length="20" default="";
	property name="AmountTotal" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="AmountPaid" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="BalanceDue" ormtype="big_decimal" precision="10" scale="2" default="0";
	// The blog's currency when the booking was made (ISO 4217, eg. USD) - see Payments.cfc. Empty on bookings from before it existed.
	property name="Currency" ormtype="string" length="3" default="";
	// A place held while paying expires at this time (the Stripe step).
	property name="HoldExpiresAt" ormtype="timestamp";
	// Long random token for the visitor's cancel and reschedule links (the emails step).
	property name="ManageToken" ormtype="string" length="64" default="";
	// The owner's private notes.
	property name="Notes" ormtype="string" length="2000" default="";
	// The post or page the booking was made from.
	property name="PostRef" ormtype="int" default="0";
	property name="ReminderSent" ormtype="boolean" default="false";
	property name="Created" ormtype="timestamp";
	property name="Date" ormtype="timestamp";
}
