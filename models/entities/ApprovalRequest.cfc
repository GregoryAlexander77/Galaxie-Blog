component displayName="ApprovalRequest" persistent="true" table="ApprovalRequest" output="no" hint="A change a program asked for with an API token that waits for a person's yes (2026-12-10, the AI management design's approval requests): publish, schedule, unpublish or delete a post, change its address, and the organizing changes that can't be undone with one click. Shown in Waiting for you on the admin home. Written by models/services/Approvals.cfc." {

	property name="ApprovalRequestId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// The token that asked, its name then, and the user it works as.
	property name="ApiTokenRef" ormtype="int" default="0";
	property name="TokenName" ormtype="string" length="100" default="";
	property name="UserRef" ormtype="int" default="0";
	// The author whose byline the post carries (0 when the change isn't about a post).
	property name="AuthorRef" ormtype="int" default="0";
	// What: publish, schedule, unpublish, delete, alias (posts); deleteCategory, mergeCategories, deleteTag, mergeTags,
	// deleteCollection, collectionMenu, pinPost (organizing). Approvals.cfc getActions() lists them.
	property name="Action" ormtype="string" length="40" default="";
	// On what: post, category, tag or collection, its id and its name when asked.
	property name="TargetKind" ormtype="string" length="20" default="";
	property name="TargetRef" ormtype="int" default="0";
	property name="TargetTitle" ormtype="string" length="255" default="";
	// The rest of what was asked, as JSON: { "at": "2026-12-12T09:00:00Z" }, { "alias": "new-address" }, { "into": 4 }...
	property name="Details" ormtype="string" length="2000" default="";
	// A few words from the program about why (plain text, shown to the person who decides).
	property name="Note" ormtype="string" length="500" default="";
	// waiting, approved, declined, withdrawn (by the program), failed (approved, but it couldn't be done any more), done (a
	// trusted token's publish, done at once).
	property name="Status" ormtype="string" length="20" default="waiting";
	property name="Created" ormtype="timestamp";
	property name="DecidedAt" ormtype="timestamp";
	property name="DecidedByRef" ormtype="int" default="0";
	// What came of it, or why it was declined.
	property name="ResultMessage" ormtype="string" length="500" default="";
}
