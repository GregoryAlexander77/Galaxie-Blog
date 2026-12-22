<!--- description: Editors may schedule and release posts (5.35, owner): the built-in Editor role gets Schedule and Release Posts, and its description says so if it is still the one Galaxie wrote. --->
<!--- 2026-12-22, 5.35. Runs once for this blog's database (the DatabaseStep table). Safe to run again.
	Which role: the built-in Editor, by its name or by the RoleUuid the installer gives it (installer/dataFiles/getRole.txt), on every
	blog in this database. What counts as changed by the owner, and is left alone:
	- An Editor role without Edit Posts (the owner took it away): it doesn't get Schedule and Release Posts either.
	- A description that isn't Galaxie's own, word for word: it stays.
	Because the step runs once, an owner who later takes Schedule and Release Posts away from Editor keeps it that way. --->
<cfscript>
	editorStepOld = "Can edit and make posts. Can also adjust categories and related posts.";
	editorStepNew = "Can edit, schedule and release existing posts. Can also adjust categories and related posts.";
	editorStepRelease = ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ReleasePost" });
	if (arrayLen(editorStepRelease)) {
		for (editorStepRole in ormExecuteQuery("FROM Role")) {
			if (compareNoCase(trim(editorStepRole.getRoleName() ?: ""), "Editor") neq 0 and compareNoCase(trim(editorStepRole.getRoleUuid() ?: ""), "7F25A20B-EE6D-612D-24A7C0CEE6483EC2") neq 0) {
				continue;
			}
			editorStepHas = ormExecuteQuery("SELECT rc.CapabilityRef.CapabilityName FROM RoleCapability rc WHERE rc.RoleRef.RoleId = :roleId", { roleId: editorStepRole.getRoleId() });
			editorStepNames = arrayToList(editorStepHas);
			if (listFindNoCase(editorStepNames, "EditPost") and not listFindNoCase(editorStepNames, "ReleasePost")) {
				transaction {
					editorStepRow = entityNew("RoleCapability");
					editorStepRow.setBlogRef(editorStepRole.getBlogRef());
					editorStepRow.setRoleRef(editorStepRole);
					editorStepRow.setCapabilityRef(editorStepRelease[1]);
					editorStepRow.setDate(now());
					entitySave(editorStepRow);
				}
				addToLog("The #editorStepRole.getRoleName()# role (#editorStepRole.getRoleId()#) may now schedule and release posts.");
			} else {
				addToLog("The #editorStepRole.getRoleName()# role (#editorStepRole.getRoleId()#) was left as it is: " & (listFindNoCase(editorStepNames, "ReleasePost") ? "it may already release posts." : "it doesn't have Edit Posts."));
			}
			if (compare(trim(editorStepRole.getDescription() ?: ""), editorStepOld) eq 0) {
				transaction {
					editorStepRole.setDescription(editorStepNew);
					entitySave(editorStepRole);
				}
			}
		}
	}
</cfscript>
