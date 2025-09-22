# premise-members.ps1
# Requires: Microsoft.Graph PowerShell module
# Usage: Run in PowerShell with appropriate permissions

# 1. Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.Read.All"



# 2. Fetch all users with relevant fields and their managers
$users = Get-MgUser -Select "displayName,mail,jobTitle,department,manager" -ExpandProperty Manager -All


# Only hardcode top-level managers, then discover all direct/indirect reports recursively
$topLevelEmails = @(
    # "stuart.clark@premisehealth.com",
    # "haden.mcwhorter@premisehealth.com",
    "jason.weinstein@premisehealth.com",
    # "john.manning@premisehealth.com",
    "ed.bush@premisehealth.com",
    "lauren.rogers@premisehealth.com",
    "zia.ullah@premisehealth.com"
)

# Build a hashtable of user emails to user objects for quick lookup
$userByEmail = @{}
foreach ($u in $users) {
    if ($u.Mail) { $userByEmail[$u.Mail.ToLower()] = $u }
}

# Recursively collect all users who are top-level or direct/indirect reports
function Collect-OrgUsers {
    param($email, $seen)
    if (-not $email) { return @() }
    if (-not $seen) { $seen = @{} }
    $email = $email.ToLower()
    if ([string]::IsNullOrWhiteSpace($email)) { return @() }
    if ($seen.ContainsKey($email)) { return @() }
    $seen[$email] = $true
    $user = $userByEmail[$email]
    if (-not $user) { return @() }
    $result = @($user)
    $directs = $users | Where-Object { $_.Manager -and $_.Manager.AdditionalProperties -and $_.Manager.AdditionalProperties.mail -and ($_.Manager.AdditionalProperties.mail.ToLower() -eq $email) }
    foreach ($d in $directs) {
        if ($d.Mail) {
            $result += Collect-OrgUsers -email $d.Mail -seen $seen
        }
    }
    return $result
}

# Collect all users to include
$orgUsers = @{}
foreach ($email in $topLevelEmails) {
    foreach ($u in Collect-OrgUsers -email $email) {
        $orgUsers[$u.Mail.ToLower()] = $u
    }
}
$users = $orgUsers.Values

# 3. Define department groups
$groups = @{
    "Developers" = @("Development", "Engineering", "Software", "Dev")
    "IT"         = @("IT", "Information Technology", "Tech Support")
    "Security"   = @("Security Operations", "InfoSec", "Cybersecurity")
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

# 6. Group by manager/team, use tables within each group, and ensure email is correct
$globalSeenEmails = @{}
foreach ($group in $groups.Keys) {
    $groupUsers = Get-UsersByGroup $users $groups[$group] |
        Where-Object { $_.Mail -and $_.DisplayName -and $_.JobTitle }
    # Find unique managers in this group
    $managers = $groupUsers | Where-Object { $_.Mail -and $_.DisplayName -and $_.JobTitle } | ForEach-Object {
        if ($_.Manager -and $_.Manager.AdditionalProperties -and $_.Manager.AdditionalProperties.mail) {
            $_.Manager.AdditionalProperties.mail.ToLower()
        } else {
            $null
        }
    } | Where-Object { $_ } | Sort-Object -Unique
    # Also include top-levels in this group
    $topLevelInGroup = $groupUsers | Where-Object {
        $m = $_.Manager; -not ($m -and $m.AdditionalProperties -and $m.AdditionalProperties.mail)
    }
    $topLevelEmails = $topLevelInGroup | ForEach-Object { $_.Mail.ToLower() } | Sort-Object -Unique
    $allManagers = ($managers + $topLevelEmails) | Sort-Object -Unique
    # Only output section if there are users
    if ($groupUsers.Count -gt 0) {
        $md += "`n## $group`n`n"
        foreach ($mgrEmail in $allManagers) {
            $mgr = $userByEmail[$mgrEmail]
            $mgrName = if ($mgr) { $mgr.DisplayName } else { $mgrEmail }
            $mgrRole = if ($mgr) { $mgr.JobTitle } else { "Manager" }
            $mgrEmailStr = if ($mgr) { $mgr.Mail } else { $mgrEmail }
            $mgrEmailLink = if ($mgrEmailStr) { "[${mgrEmailStr}](mailto:${mgrEmailStr})" } else { "" }
            $md += "### $mgrName ($mgrRole, $mgrEmailLink)`n`n"
            $md += "| Name | Role | Email |`n"
            $md += "|------|------|-------|`n"
            $directs = $groupUsers | Where-Object {
                $_.Manager -and $_.Manager.AdditionalProperties -and $_.Manager.AdditionalProperties.mail -and ($_.Manager.AdditionalProperties.mail.ToLower() -eq $mgrEmail)
            }
            # If this is a top-level manager, include them as well
            if ($topLevelEmails -contains $mgrEmail) {
                $directs = @($userByEmail[$mgrEmail]) + $directs
            }
            $directs = $directs | Sort-Object DisplayName
            foreach ($u in $directs) {
                $email = $u.Mail
                if ($email) { $email = $email.ToLower() }
                if (-not $email -or $globalSeenEmails.ContainsKey($email)) { continue }
                $globalSeenEmails[$email] = $true
                $name = $u.DisplayName -replace '\|', '\|'
                $role = $u.JobTitle -replace '\|', '\|'
                $emailLink = if ($email) { "[${email}](mailto:${email})" } else { "" }
                $md += "| $name | $role | $emailLink |`n"
            }
            $md += "`n"
        }
    }
}

# # 7. Write to file
# # 7a. Append all unique departments (debugging)
# $departments = $users | Where-Object { $_.Department } | ForEach-Object { $_.Department } | Sort-Object -Unique
# $md += "`n---`n"
# $md += "### Debug: All Departments in Directory`n`n"
# foreach ($dept in $departments) {
#     $md += "- $dept`n"
# }

# 7b. Write to file
$md | Set-Content -Path "premise-members.md" -Encoding UTF8

Write-Host "premise-members.md generated successfully."