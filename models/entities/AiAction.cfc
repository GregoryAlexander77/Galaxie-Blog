component displayName="AiAction" persistent="true" table="AiAction" output="no" hint="One change asked for with an API token (2026-12-09, the AI management design's audit log): who, with which token, what, on which post or picture, and what came of it. Written by models/services/PublicApi.cfc for every POST, PATCH and DELETE, refused ones too. Kept for a year." {

	property name="AiActionId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="Occurred" ormtype="timestamp";
	property name="ApiTokenRef" ormtype="int" default="0";
	// The token's name when it was used, so the log still reads well after the token is deleted.
	property name="TokenName" ormtype="string" length="100" default="";
	// The user the token works as (0 when it has none).
	property name="UserRef" ormtype="int" default="0";
	// The author a draft was written for, when there is one.
	property name="AuthorRef" ormtype="int" default="0";
	// POST, PATCH or DELETE, and the route: /drafts, /media/12.
	property name="Method" ormtype="string" length="10" default="";
	property name="Route" ormtype="string" length="200" default="";
	// What it changed: "post 12", "media 40".
	property name="Target" ormtype="string" length="100" default="";
	// One line about it: "Saved the draft 'My trip'".
	property name="Summary" ormtype="string" length="500" default="";
	// The post's newest revision before and after the change (PostRevision), when it changed a post.
	property name="BeforeRevisionRef" ormtype="int" default="0";
	property name="AfterRevisionRef" ormtype="int" default="0";
	// The answer's status and, when it was refused, its code (not_allowed, writes_off...).
	property name="Status" ormtype="int" default="0";
	property name="Result" ormtype="string" length="60" default="";
	property name="IpAddress" ormtype="string" length="60" default="";
	// Organizing changes (2026-12-10): what the change replaced, as JSON for Organizing.cfc undoChange, so the log's Undo can put
	// it back. Empty when it can't be undone. UndoneAt (yyyy-mm-dd HH:nn) and UndoneByRef once a person undid it.
	property name="UndoData" ormtype="string" length="4000" default="";
	property name="UndoneAt" ormtype="string" length="20" default="";
	property name="UndoneByRef" ormtype="int" default="0";
}
