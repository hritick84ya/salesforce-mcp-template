/**
 * MCP tool search_accounts (read). Finds accounts by name and returns one line per match with
 * the Id the AI needs for get_account_brief or log_call.
 */
public with sharing class McpSearchAccounts {
    public class Request {
        @InvocableVariable(label='Query' description='Part of the account name to search for, at least 2 characters. Example: "acme".' required=true)
        public String query;

        @InvocableVariable(label='Limit' description='Maximum results, 1 to 10. Default 5.')
        public Integer maxResults;
    }

    public class Result {
        @InvocableVariable(label='OK' description='True when the search ran.')
        public Boolean ok = false;

        @InvocableVariable(label='Count' description='Number of accounts found.')
        public Integer count = 0;

        @InvocableVariable(label='Accounts' description='One line per account: name, industry, location, owner and Id.')
        public String accounts;

        @InvocableVariable(label='Message' description='What happened and what to do next.')
        public String message;
    }

    @InvocableMethod(
        label='Search Accounts'
        description='Searches accounts by name and returns their Ids. Use the Id with get_account_brief or log_call.'
    )
    public static List<Result> search(List<Request> requests) {
        List<Result> results = new List<Result>();
        for (Request req : requests) {
            results.add(searchOne(req));
        }
        return results;
    }

    private static Result searchOne(Request req) {
        Result r = new Result();
        String q = McpToolSupport.clean(req.query, 80);
        if (q.length() < 2) {
            r.message = 'Give at least 2 characters of the account name.';
            return r;
        }
        Integer n = req.maxResults == null ? 5 : Math.max(1, Math.min(10, req.maxResults));
        String pattern = '%' + McpToolSupport.likeEscape(q) + '%';
        try {
            List<String> lines = new List<String>();
            for (Account a : [
                SELECT Id, Name, Industry, BillingCity, BillingCountry, Owner.Name
                FROM Account
                WHERE Name LIKE :pattern
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT :n
            ]) {
                String place = McpToolSupport.joinNonBlank(new List<String>{ a.BillingCity, a.BillingCountry }, ', ');
                lines.add('- ' + a.Name + ' | ' + McpToolSupport.orDash(a.Industry) + ' | ' + McpToolSupport.orDash(place) +
                    ' | owner ' + a.Owner.Name + ' | Id ' + a.Id);
            }
            r.ok = true;
            r.count = lines.size();
            r.accounts = String.join(lines, '\n');
            r.message = lines.isEmpty()
                ? 'No accounts match "' + q + '". Try a shorter or different part of the name.'
                : 'Found ' + lines.size() + ' account(s). Use an Id with get_account_brief for details.';
        } catch (Exception e) {
            r.message = McpToolSupport.friendly(e);
        }
        return r;
    }
}
