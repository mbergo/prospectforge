const { getStudentContainer, getMentorContainer, addTimestamps } = require('../shared/cosmos-client');

module.exports = async function (context, req) {
    context.log('Update Application endpoint triggered');

    const { type, id } = context.bindingData;
    const updates = req.body;

    // Validate application type
    if (type !== 'student' && type !== 'mentor') {
        context.res = {
            status: 400,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: {
                error: "Invalid application type. Must be 'student' or 'mentor'"
            }
        };
        return;
    }

    const container = type === 'student' ? getStudentContainer() : getMentorContainer();

    try {
        // Get the existing item
        const { resource: existingItem } = await container.item(id, id).read();

        if (!existingItem) {
            context.res = {
                status: 404,
                headers: {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                body: {
                    error: "Application not found"
                }
            };
            return;
        }

        // Update only allowed fields
        const allowedUpdates = ['application_status', 'notes'];
        const updatedItem = { ...existingItem };

        for (const field of allowedUpdates) {
            if (updates.hasOwnProperty(field)) {
                updatedItem[field] = updates[field];
            }
        }

        // Validate status if provided
        if (updates.application_status) {
            const validStatuses = ['pending', 'reviewed', 'interview', 'accepted', 'rejected'];
            if (!validStatuses.includes(updates.application_status)) {
                context.res = {
                    status: 400,
                    headers: {
                        'Content-Type': 'application/json',
                        'Access-Control-Allow-Origin': '*'
                    },
                    body: {
                        error: `Invalid status. Must be one of: ${validStatuses.join(', ')}`
                    }
                };
                return;
            }
        }

        // Add updated timestamp
        addTimestamps(updatedItem, true);

        // Replace the item
        const { resource: updated } = await container.item(id, id).replace(updatedItem);

        context.res = {
            status: 200,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: updated
        };
    } catch (error) {
        context.log.error('Error in update-application function:', error);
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