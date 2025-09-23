
# premise-members.ps1
# Requires: Microsoft.Graph PowerShell module
# Usage: Run in PowerShell with appropriate permissions

# 1. Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.Read.All"

# 2. Fetch all users with relevant fields and their managers
$users = Get-MgUser -Select "displayName,mail,jobTitle,department,manager" -ExpandProperty Manager -All

# Build a hashtable of user emails to user objects for quick lookup
$userByEmail = @{}
foreach ($u in $users) {
    if ($u.Mail) {
        $userByEmail[$u.Mail.ToLower()] = $u
    }
}

# Department Groups
# - Development
# - IT
# - Security

# Departments
# - Data Management
# - Development Management
# - Enterprise Architecture
# - Infrast - Customer Spt
# - Infrast - Engineering
# - Infrast - Inventory
# - Infrast - Telcom & Data
# - Infrastructure Apps
# - Infrastructure-Impl/Field
# - Operations - General
# - Security Operations

# Employee Roles (in JobTitle)
# - Vice President (VP)
# - Vice President Assistant (VPA)
# - Director (Dir)
# - Manager (Mgr)
# - Team Member (no specific keyword, just those reporting to a manager)

# 3. Define department groups (we made these group names) and their departments (real department names)
# Use [ordered] to guarantee group and department order in all PowerShell versions
$groups = [ordered]@{
    "Development" = @(
        "Development Management",
        "Enterprise Architecture"
    )
    "Security" = @(
        "Security Operations"
    )
    "IT" = @(
        "Data Management",
        # "Infrast - Customer Spt",
        "Infrast - Engineering",
        # "Infrast - Inventory",
        # "Infrast - Telcom & Data",
        "Infrastructure Apps"
        # "Infrastructure-Impl/Field",
        # "Operations - General"
    )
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

# 6. Group by department group > department > director > manager > team
foreach ($group in $groups.Keys) {
    $subGroups = $groups[$group]
    # Ensure exactly one blank line before group heading
    $md = $md.TrimEnd("`n") + "`n`n## $group`n`n"
    foreach ($sub in $subGroups) {
        $usersInSub = $users | Where-Object {
            $_.Department -eq $sub -and $_.Mail -and $_.DisplayName -and $_.JobTitle -and
            ($_.Mail -notmatch '\.ph@') -and
            ($_.DisplayName -notmatch '(?i)\.ph$')
        }
        if ($usersInSub.Count -eq 0) { continue }

        # Buffer department output
        $deptMd = ""
        $seenEmails = @{}
        $hasOutput = $false

        # Find directors in this department (match 'Dir' case-insensitive)
        $directors = $usersInSub | Where-Object { $_.JobTitle -match '(?i)Dir' -and $_.JobTitle }
        foreach ($director in ($directors | Sort-Object @{ Expression = { $_.JobTitle }; Ascending = $true }, @{ Expression = { $_.DisplayName }; Ascending = $true })) {
            $email = $director.Mail.ToLower()
            if ($seenEmails.ContainsKey($email)) { continue }
            $seenEmails[$email] = $true
            $deptMd += "**Director:** $($director.DisplayName) ($($director.JobTitle)) - [$email](mailto:$email)`n"
            $hasOutput = $true

            # Find managers reporting to this director (match 'mgr' case-insensitive)
            $managers = $usersInSub | Where-Object {
                $_.JobTitle -match '(?i)Mgr' -and $_.JobTitle -and
                $_.Manager -and
                $_.Manager.AdditionalProperties.mail -and
                ($_.Manager.AdditionalProperties.mail.ToLower() -eq $director.Mail.ToLower())
            }
            foreach ($manager in ($managers | Sort-Object @{ Expression = { $_.JobTitle }; Ascending = $true }, @{ Expression = { $_.DisplayName }; Ascending = $true })) {
                $mEmail = $manager.Mail.ToLower()
                if ($seenEmails.ContainsKey($mEmail)) { continue }
                $seenEmails[$mEmail] = $true
                $deptMd += "`n- **Manager:** $($manager.DisplayName) ($($manager.JobTitle)) - [$mEmail](mailto:$mEmail)`n"
                $hasOutput = $true

                # Find team members reporting to this manager
                $team = $usersInSub | Where-Object {
                    $_.Manager -and
                    $_.Manager.AdditionalProperties.mail -and
                    ($_.Manager.AdditionalProperties.mail.ToLower() -eq $manager.Mail.ToLower()) -and
                    $_.JobTitle
                }
                if ($team.Count -gt 0) {
                    $deptMd += "  - Team:`n"
                    foreach ($member in ($team | Sort-Object @{ Expression = { $_.JobTitle }; Ascending = $true }, @{ Expression = { $_.DisplayName }; Ascending = $true })) {
                        $memEmail = $member.Mail.ToLower()
                        if ($seenEmails.ContainsKey($memEmail)) { continue }
                        $seenEmails[$memEmail] = $true
                        $deptMd += "    - $($member.DisplayName) ($($member.JobTitle)) - [$memEmail](mailto:$memEmail)`n"
                        $hasOutput = $true
                    }
                }
            }

            # Find non-manager direct reports to this director
            $nonMgrTeam = $usersInSub | Where-Object {
                $_.Manager -and
                $_.Manager.AdditionalProperties.mail -and
                ($_.Manager.AdditionalProperties.mail.ToLower() -eq $director.Mail.ToLower()) -and
                ($_.JobTitle -notmatch '(?i)Mgr') -and
                $_.JobTitle
            }
            if ($nonMgrTeam.Count -gt 0) {
                $deptMd += "`n- Team:`n"
                foreach ($member in ($nonMgrTeam | Sort-Object @{ Expression = { $_.JobTitle }; Ascending = $true }, @{ Expression = { $_.DisplayName }; Ascending = $true })) {
                    $memEmail = $member.Mail.ToLower()
                    if ($seenEmails.ContainsKey($memEmail)) { continue }
                    $seenEmails[$memEmail] = $true
                    $deptMd += "  - $($member.DisplayName) ($($member.JobTitle)) - [$memEmail](mailto:$memEmail)`n"
                    $hasOutput = $true
                }
            }

            $deptMd += "`n"
        }

        # Only show department heading if there is actual output
        if ($hasOutput) {
            $md = $md.TrimEnd("`n") + "`n`n### $sub`n`n" + $deptMd + "`n"
        }
    }
}

# 7. Write to file

# Remove multiple blank lines at end of file (MD012)
$md = $md -replace "(\n){3,}$", "\n\n"
$md | Set-Content -Path "premise-members.md" -Encoding UTF8

Write-Host "premise-members.md generated successfully."