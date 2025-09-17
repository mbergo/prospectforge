const { v4: uuidv4 } = require('uuid');
const { getMentorContainer, addTimestamps, buildQuery, paginateQuery } = require('../shared/cosmos-client');

module.exports = async function (context, req) {
    context.log('Mentor Applications endpoint triggered');

    const container = getMentorContainer();

    try {
        if (req.method === 'GET') {
            // GET: List mentor applications with pagination and filtering
            const page = parseInt(req.query.page) || 1;
            const limit = parseInt(req.query.limit) || 10;
            const search = req.query.search || '';
            const status = req.query.status || '';

            const filters = { search, status };
            const { query, parameters } = buildQuery('mentor_applications', filters);
            const result = await paginateQuery(container, query, parameters, page, limit);

            context.res = {
                status: 200,
                headers: {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                body: result
            };
        }
        else if (req.method === 'POST') {
            // POST: Create new mentor application
            const application = req.body;

            // Validate required fields
            const requiredFields = ['full_name', 'email', 'company', 'job_title', 'business_problems'];
            for (const field of requiredFields) {
                if (!application[field]) {
                    context.res = {
                        status: 400,
                        headers: {
                            'Content-Type': 'application/json',
                            'Access-Control-Allow-Origin': '*'
                        },
                        body: {
                            error: `Missing required field: ${field}`
                        }
                    };
                    return;
                }
            }

            // Check for duplicate email
            const { resources: existing } = await container.items
                .query({
                    query: "SELECT * FROM c WHERE c.email = @email",
                    parameters: [{ name: "@email", value: application.email }]
                })
                .fetchAll();

            if (existing.length > 0) {
                context.res = {
                    status: 409,
                    headers: {
                        'Content-Type': 'application/json',
                        'Access-Control-Allow-Origin': '*'
                    },
                    body: {
                        error: "An application with this email already exists"
                    }
                };
                return;
            }

            // Add metadata
            application.id = uuidv4();
            application.application_status = application.application_status || 'pending';
            addTimestamps(application);

            // Create the item
            const { resource: created } = await container.items.create(application);

            context.res = {
                status: 201,
                headers: {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                body: created
            };
        }
    } catch (error) {
        context.log.error('Error in mentor-applications function:', error);
        context.res = {
            status: 500,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: {
                error: "Internal server error",
                message: error.message
            }
        };
    }
};