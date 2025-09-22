# premise-members.ps1
# Requires: Microsoft.Graph PowerShell module
# Usage: Run in PowerShell with appropriate permissions

# 1. Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.Read.All"

# 2. Fetch all users with relevant fields
$users = Get-MgUser -Select "displayName,mail,jobTitle,department" -All

# 3. Define department groups
$groups = @{
    "Developers" = @("Development", "Engineering", "Software", "Dev")
    "IT"         = @("IT", "Information Technology", "Tech Support")
    "Security"   = @("Security", "InfoSec", "Cybersecurity")
}

# 4. Helper: Filter users by department keywords
function Get-UsersByGroup($users, $keywords) {
    return $users | Where-Object {
        $dept = $_.Department
        foreach ($kw in $keywords) {
            if ($dept -and $dept -match $kw) { return $true }
        }
        return $false
    }
}


# 5. Start Markdown output with AI awareness comment
$md = @"
<!--
Copilot/AI: This file lists key team members, their roles, and contact info for project collaboration, code review, escalation, and task delegation. Use this file to suggest contacts for code review, escalation, or technical questions based on role or department. Keep this file up to date for accurate suggestions.
-->

# Premise Members Directory

This file is auto-generated from Microsoft 365 directory.  
Lists key team members, their roles, and contact info for collaboration, code review, and escalation.

"@



# 6. For each group, add a Markdown table with global deduplication and sorting
$globalSeenEmails = @{}
foreach ($group in $groups.Keys) {
    $md += "## $group`n`n"
    $md += "| Name | Role | Email |`n"
    $md += "|------|------|-------|`n"
    $groupUsers = Get-UsersByGroup $users $groups[$group] |
        Where-Object { $_.Mail -and $_.DisplayName -and $_.JobTitle }
    # Sort users by DisplayName
    $groupUsers = $groupUsers | Sort-Object DisplayName
    foreach ($u in $groupUsers) {
        $email = $u.Mail.ToLower()
        if (-not $globalSeenEmails.ContainsKey($email)) {
            $globalSeenEmails[$email] = $true
            $name = $u.DisplayName -replace '\|', '\|'
            $role = $u.JobTitle -replace '\|', '\|'
            $md += "| $name | $role | $u.Mail |`n"
        }
    }
    $md += "`n"
}

# 7. Write to file
$md | Set-Content -Path "premise-members.md" -Encoding UTF8

Write-Host "premise-members.md generated successfully."