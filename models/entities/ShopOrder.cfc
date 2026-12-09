component displayName="ShopOrder" persistent="true" table="ShopOrder" output="no" hint="One shop order (2026-10-20): who bought, where it ships, the amounts and its status. Made when the buyer goes to Stripe's checkout (pending) and only marked paid by Stripe's verified webhook. Managed by models/Shop.cfc; its products are in ShopOrderItem." {

	property name="ShopOrderId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// A random token for the buyer's links (the thank-you page, downloads).
	property name="OrderToken" ormtype="string" length="64" default="";
	property name="Name" ormtype="string" length="255" default="";
	property name="Email" ormtype="string" length="255" default="";
	// The signed-in member who bought it (BlogMember.MemberId), or 0.
	property name="MemberRef" ormtype="int" default="0";
	// The shipping address Stripe collected (physical products only).
	property name="ShipName" ormtype="string" length="255" default="";
	property name="ShipLine1" ormtype="string" length="255" default="";
	property name="ShipLine2" ormtype="string" length="255" default="";
	property name="ShipCity" ormtype="string" length="255" default="";
	property name="ShipState" ormtype="string" length="255" default="";
	property name="ShipPostalCode" ormtype="string" length="50" default="";
	property name="ShipCountry" ormtype="string" length="10" default="";
	property name="NeedsShipping" ormtype="boolean" default="false";
	property name="Subtotal" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="ShippingAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="TaxAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="DiscountAmount" ormtype="big_decimal" precision="10" scale="2" default="0";
	// What Stripe took (after any promotion code).
	property name="Total" ormtype="big_decimal" precision="10" scale="2" default="0";
	property name="Currency" ormtype="string" length="3" default="";
	// pending, paid, shipped, refunded, partlyRefunded, expired, cancelled
	property name="Status" ormtype="string" length="20" default="pending";
	property name="TestMode" ormtype="boolean" default="true";
	property name="PaidAt" ormtype="timestamp";
	property name="ShippedAt" ormtype="timestamp";
	property name="Created" ormtype="timestamp";
	property name="Date" ormtype="timestamp";
}
