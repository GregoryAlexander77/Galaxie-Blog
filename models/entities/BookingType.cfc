component displayName="BookingType" persistent="true" table="BookingType" output="no" hint="Something visitors can book with the blog owner, eg. 'Consultation, 25 minutes' (2026-10-14). It offers one or more LocationOptions (LocationOptionLookup), and its times come from the owner's hours (AvailabilityRule). The payment fields are here from the start so adding payments (the Stripe step) changes nothing else. Managed by models/Bookings.cfc. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 3." {

	property name="BookingTypeId" fieldtype="id" generator="native" setter="false";
	// Plain numbers, not ORM relationships (as in WebForm.cfc).
	property name="BlogRef" ormtype="int" default="0";
	property name="Name" ormtype="string" length="125" default="";
	// Unique per blog; used to place the booking widget in a post, so it doesn't change when the name does.
	property name="Alias" ormtype="string" length="100" default="";
	// Optional heading the type is listed under, eg. "Existing clients", "Pets", "Youth".
	property name="Category" ormtype="string" length="100" default="";
	property name="Description" ormtype="string" length="4000" default="";
	// An optional picture shown beside the type on the booking page (2026-10-22), in /assets/images/bookings/.
	property name="ImageUrl" ormtype="string" length="500" default="";
	property name="DurationMinutes" ormtype="int" default="60";
	// How often start times are offered: 15, 30, 60, or 0 = back to back (every DurationMinutes).
	property name="StartIntervalMinutes" ormtype="int" default="30";
	property name="BufferBeforeMinutes" ormtype="int" default="0";
	property name="BufferAfterMinutes" ormtype="int" default="0";
	// oneOnOne: one booking per time. group: up to GroupSize people per time.
	property name="BookingMode" ormtype="string" length="20" default="oneOnOne";
	property name="GroupSize" ormtype="int" default="1";
	// Payments. Price 0 = free. PricingUnit: perBooking or perPerson (groups). PaymentOption: free, full, deposit or
	// visitorChooses. BalanceCollection: inPerson or online. Set up in the Stripe step; stored now so nothing changes then.
	property name="Price" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="PricingUnit" ormtype="string" length="20" default="perBooking";
	property name="PaymentOption" ormtype="string" length="20" default="free";
	property name="DepositAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="DepositIsPercent" ormtype="boolean" default="false";
	property name="BalanceCollection" ormtype="string" length="20" default="inPerson";
	property name="RefundHours" ormtype="int" default="24";
	// A member group booking this gives (2026-11-19, members-only step 7): "4|end" (MemberGroups.cfc parseGroupAccess), or empty.
	property name="MemberGroupAccess" ormtype="string" length="50" default="";
	// The intake form (a WebForm) asked when booking; 0 = none.
	property name="WebFormRef" ormtype="int" default="0";
	// Booking rules
	property name="MinNoticeHours" ormtype="int" default="24";
	property name="MaxDaysAhead" ormtype="int" default="60";
	property name="DailyLimit" ormtype="int" default="0" hint="Most bookings of this type in one day; 0 = no limit.";
	property name="RequiresApproval" ormtype="boolean" default="false";
	property name="ReminderHours" ormtype="int" default="24" hint="Hours before the booking to send the reminder; 0 = none.";
	property name="Active" ormtype="boolean" default="true";
	property name="SortOrder" ormtype="int" default="0";
	property name="Created" ormtype="timestamp";
	property name="Date" ormtype="timestamp";
}
