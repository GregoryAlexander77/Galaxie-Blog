component displayName="Subscriber" persistent="true" table="Subscriber" output="no" hint="ORM logic for the new Subscriber table" {

	property name="SubscriberId" fieldtype="id" generator="native" setter="false";
	// Many subscribers to one blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Stores the IP address and other user information.
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" missingrowignored="true";
	// Psuedo column that will not be placed into the actual database. We are using the PostSubscriber table as an intermediatory table to store the many to many relationships between a post and a subscriber.
	property name="SubscriberPosts" singularname="SubscriberPost" ormtype="int" fieldtype="many-to-many" cfc="Post" fkcolumn="SubscriberRef" inversejoincolumn="PostRef" inverse="true" linktable="PostSubscriber" type="array" cascade="all" missingRowIgnored="true";
	property name="SubscriberEmail" ormtype="string" length="255" default="";
	property name="SubscriberToken" ormtype="string" length="35" default="" hint="";
	property name="SubscriberVerified" ormtype="boolean" default="false";
	property name="SubscribeAll" ormtype="boolean" default="false";
	property name="Active" ormtype="boolean" default="true";
	property name="Date" ormtype="timestamp";
}
