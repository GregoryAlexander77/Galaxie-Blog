component displayName="Payment" persistent="true" table="Payment" output="no" hint="One online payment attempt (2026-10-15): a Stripe Checkout Session for a booking (later an RSVP), its amounts and what happened to it. No card data is ever stored; the provider's ids link to its dashboard. Managed by models/Payments.cfc. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 4." {

	property name="PaymentId" fieldtype="id" generator="native" setter="false";
	// Plain numbers, not ORM relationships (as in WebForm.cfc).
	property name="BlogRef" ormtype="int" default="0";
	property name="BookingRef" ormtype="int" default="0";
	property name="WebFormSubmissionRef" ormtype="int" default="0";
	// A shop order (models/Shop.cfc, 2026-10-20).
	property name="ShopOrderRef" ormtype="int" default="0";
	// stripe (paypal later)
	property name="Provider" ormtype="string" length="20" default="stripe";
	// The Checkout Session id (cs_...) and, once paid, the PaymentIntent id (pi_...).
	property name="ProviderSessionId" ormtype="string" length="255" default="";
	property name="ProviderPaymentId" ormtype="string" length="255" default="";
	// What this payment is for: full or deposit (balance later).
	property name="Purpose" ormtype="string" length="20" default="full";
	property name="Amount" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="TaxAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	// What Stripe actually took (after any promotion code), in the currency below.
	property name="AmountPaid" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="RefundedAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="Currency" ormtype="string" length="3" default="";
	// pending, paid, expired, cancelled, refunded, partlyRefunded
	property name="Status" ormtype="string" length="20" default="pending";
	property name="TestMode" ormtype="boolean" default="true";
	property name="Created" ormtype="timestamp";
	property name="Date" ormtype="timestamp";
}
