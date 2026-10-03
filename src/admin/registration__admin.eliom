module Handler = Handler__admin
module Service = Service__admin

let routes =
  Registration_lib.
    [
      (Service.main, Handler.main);
      (Service.Auth_admin.main, Handler.Auth_admin.main);
      (Service.Auth_admin.user_creation, Handler.Auth_admin.user_creation);
      (Service.Auth_admin.user_edition, Handler.Auth_admin.user_edition);
      (Service.Auth_admin.create_user, Handler.Auth_admin.create_user);
      (Service.Auth_admin.update_user, Handler.Auth_admin.update_user);
      (Service.Auth_admin.delete_user, Handler.Auth_admin.delete_user);
    ]
