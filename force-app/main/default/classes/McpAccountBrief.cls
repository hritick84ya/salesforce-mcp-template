/**
 * MCP tool get_account_brief (read). One call returns what a person wants before a meeting:
 * the account, key contacts, open opportunities, open cases and recent activity, as compact text.
 */
public with sharing class McpAccountBrief {
    public class Request {
        @InvocableVariable(label='Account Id' description='The account Id from search_accounts (starts with 001).' required=true)
        public String accountId;
    }

    public class Result {
        @InvocableVariable(label='OK' description='True when the brief was built.')
        public Boolean ok = false;

        @InvocableVariable(label='Brief' description='The account brief as readable text.')
        public String brief;

        @InvocableVariable(label='Message' description='What happened and what to do next.')
        public String message;
    }

    @InvocableMethod(
        label='Get Account Brief'
        description='Returns a short brief for one account: details, contacts, open opportunities, open cases and recent activity.'
    )
    public static List<Result> brief(List<Request> requests) {
        List<Result> results = new List<Result>();
        for (Request req : requests) {
            results.add(briefOne(req));
        }
        return results;
    }

    private static Result briefOne(Request req) {
        Result r = new Result();
        Id accountId = McpToolSupport.toId(req.accountId);
        if (accountId == null || accountId.getSobjectType() != Account.SObjectType) {
            r.message = 'That is not an account Id. Call search_accounts first and use the Id it returns.';
            return r;
        }
        try {
            List<Account> found = [
                SELECT Id, Name, Industry, Type, Website, Phone, BillingCity, BillingCountry,
                    AnnualRevenue, NumberOfEmployees, Owner.Name
                FROM Account WHERE Id = :accountId WITH USER_MODE LIMIT 1
            ];
            if (found.isEmpty()) {
                r.message = 'No account with that Id, or you cannot see it. Call search_accounts to find the right one.';
                return r;
            }
            Account a = found[0];
            List<String> out = new List<String>();
            out.add('# ' + a.Name);
            out.add(McpToolSupport.joinNonBlank(new List<String>{
                a.Industry, a.Type,
                McpToolSupport.joinNonBlank(new List<String>{ a.BillingCity, a.BillingCountry }, ', ')
            }, ' · '));
            out.add('Owner: ' + a.Owner.Name +
                ' | Revenue: ' + McpToolSupport.money(a.AnnualRevenue) +
                ' | Employees: ' + (a.NumberOfEmployees == null ? '-' : String.valueOf(a.NumberOfEmployees)) +
                ' | Web: ' + McpToolSupport.orDash(a.Website));

            out.add('\n## Contacts');
            List<Contact> contacts = [
                SELECT Id, Name, Title, Email, Phone FROM Contact
                WHERE AccountId = :accountId WITH USER_MODE
                ORDER BY LastModifiedDate DESC LIMIT 5
            ];
            for (Contact c : contacts) {
                out.add('- ' + c.Name + ' | ' + McpToolSupport.orDash(c.Title) + ' | ' +
                    McpToolSupport.orDash(c.Email) + ' | Id ' + c.Id);
            }
            if (contacts.isEmpty()) {
                out.add('- none');
            }

            out.add('\n## Open opportunities');
            List<Opportunity> opps = [
                SELECT Id, Name, StageName, Amount, CloseDate FROM Opportunity
                WHERE AccountId = :accountId AND IsClosed = false WITH USER_MODE
                ORDER BY CloseDate ASC LIMIT 5
            ];
            for (Opportunity o : opps) {
                out.add('- ' + o.Name + ' | ' + o.StageName + ' | ' + McpToolSupport.money(o.Amount) +
                    ' | closes ' + McpToolSupport.day(o.CloseDate) + ' | Id ' + o.Id);
            }
            if (opps.isEmpty()) {
                out.add('- none');
            }

            out.add('\n## Open cases');
            List<Case> cases = [
                SELECT Id, CaseNumber, Subject, Priority, Status FROM Case
                WHERE AccountId = :accountId AND IsClosed = false WITH USER_MODE
                ORDER BY CreatedDate DESC LIMIT 5
            ];
            for (Case c : cases) {
                out.add('- #' + c.CaseNumber + ' ' + McpToolSupport.orDash(c.Subject) + ' | ' +
                    McpToolSupport.orDash(c.Priority) + ' | ' + c.Status);
            }
            if (cases.isEmpty()) {
                out.add('- none');
            }

            out.add('\n## Recent activity');
            List<Task> tasks = [
                SELECT Subject, ActivityDate, Status, Description FROM Task
                WHERE WhatId = :accountId WITH USER_MODE
                ORDER BY CreatedDate DESC LIMIT 5
            ];
            for (Task t : tasks) {
                out.add('- ' + McpToolSupport.day(t.ActivityDate) + ' ' + McpToolSupport.orDash(t.Subject) +
                    ' (' + t.Status + ')' +
                    (String.isBlank(t.Description) ? '' : ': ' + t.Description.normalizeSpace().left(140)));
            }
            if (tasks.isEmpty()) {
                out.add('- none');
            }

            r.ok = true;
            r.brief = McpToolSupport.clip(String.join(out, '\n'));
            r.message = 'Brief ready. To record a conversation with this account, use log_call with the account Id.';
        } catch (Exception e) {
            r.message = McpToolSupport.friendly(e);
        }
        return r;
    }
}
