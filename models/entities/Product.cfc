component displayName="Product" persistent="true" table="Product" output="no" hint="Something the blog sells (2026-10-20): a physical item (shipped, one flat shipping price), a digital file (a download link that expires) or a service. Placed in posts, pages and scenes like a form, and sold through Stripe's hosted checkout. Managed by models/Shop.cfc." {

	property name="ProductId" fieldtype="id" generator="native" setter="false";
	// Plain numbers, not ORM relationships (as in WebForm.cfc).
	property name="BlogRef" ormtype="int" default="0";
	property name="Name" ormtype="string" length="255" default="";
	// The product's short name in the placeholder that puts it in a post (data-product="...").
	property name="Alias" ormtype="string" length="100" default="";
	// Long text: the column type is set for the blog's database by DatabaseOrmTypes.cfc.
	property name="Description" ormtype="string" sqltype="nvarchar(max)" default="";
	property name="ImageUrl" ormtype="string" length="500" default="";
	// physical, digital or service
	property name="Kind" ormtype="string" length="20" default="physical";
	property name="Price" ormtype="big_decimal" precision="10" scale="2" default="0";
	// Physical products: the flat shipping price (0 = free). An order pays the highest of its products' prices, once.
	property name="ShippingPrice" ormtype="big_decimal" precision="10" scale="2" default="0";
	// Stock: only counted when TrackStock is on; at 0 the product shows Sold out.
	property name="TrackStock" ormtype="boolean" default="false";
	property name="Stock" ormtype="int" default="0";
	// Digital products: the stored file's name (random, in the shop's private folder) and the name the buyer downloads it as.
	property name="FileName" ormtype="string" length="255" default="";
	property name="FileDisplayName" ormtype="string" length="255" default="";
	property name="Active" ormtype="boolean" default="true";
	// A member group buying this gives (2026-11-19, members-only step 8): "4|always" or "4|days:30" (MemberGroups.cfc), or empty.
	property name="MemberGroupAccess" ormtype="string" length="50" default="";
	property name="Created" ormtype="timestamp";
	property name="Date" ormtype="timestamp";
}
