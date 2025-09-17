const { CosmosClient } = require("@azure/cosmos");

// Initialize Cosmos DB client
const endpoint = process.env.CosmosDBEndpoint;
const key = process.env.CosmosDBKey;
const databaseId = process.env.DATABASE_NAME || "ProspectForgeDB";

if (!endpoint || !key) {
    throw new Error("Cosmos DB connection settings are missing. Please check environment variables.");
}

const client = new CosmosClient({ endpoint, key });
const database = client.database(databaseId);

// Get containers
const getStudentContainer = () => database.container("student_applications");
const getMentorContainer = () => database.container("mentor_applications");

// Helper function to add timestamps
function addTimestamps(item, isUpdate = false) {
    const now = new Date().toISOString();
    if (!isUpdate) {
        item.created_at = now;
    }
    item.updated_at = now;
    return item;
}

// Helper function to build query with filters
function buildQuery(containerName, filters = {}) {
    let query = `SELECT * FROM c`;
    const parameters = [];
    const conditions = [];

    if (filters.search) {
        conditions.push(`(CONTAINS(LOWER(c.full_name), LOWER(@search)) OR CONTAINS(LOWER(c.email), LOWER(@search)))`);
        parameters.push({ name: "@search", value: filters.search });
    }

    if (filters.status) {
        conditions.push(`c.application_status = @status`);
        parameters.push({ name: "@status", value: filters.status });
    }

    if (conditions.length > 0) {
        query += ` WHERE ${conditions.join(" AND ")}`;
    }

    query += ` ORDER BY c.created_at DESC`;

    return { query, parameters };
}

// Pagination helper
async function paginateQuery(container, query, parameters, page = 1, limit = 10) {
    const offset = (page - 1) * limit;
    const paginatedQuery = `${query} OFFSET ${offset} LIMIT ${limit}`;

    const { resources: items } = await container.items
        .query({
            query: paginatedQuery,
            parameters
        })
        .fetchAll();

    // Get total count
    const countQuery = query.replace("SELECT *", "SELECT VALUE COUNT(1)");
    const { resources: countResult } = await container.items
        .query({
            query: countQuery,
            parameters
        })
        .fetchAll();

    const total = countResult[0] || 0;

    return {
        data: items,
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit)
    };
}

module.exports = {
    client,
    database,
    getStudentContainer,
    getMentorContainer,
    addTimestamps,
    buildQuery,
    paginateQuery
};