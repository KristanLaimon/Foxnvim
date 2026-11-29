const mySqlString = `
  select * from another;

  select 
    name, 
    email
  from users
  inner join users_extended_info uxi on users.id = uxi.user_id
`;
